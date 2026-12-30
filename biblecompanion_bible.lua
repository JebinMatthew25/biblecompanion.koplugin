--[[--
Which verses is a selection from? The core asks each Bible format in formats/.

KOReader gives the HTML around the selection: from the page before it to two
pages after, with "\1" where the selection starts and "\2" where it ends, plus
the table-of-contents headings at the selection ("The Gospel According to John",
"Chapter 3" or "யோவான் 3").

A format (formats/<name>.lua) returns a table:

    name   = "…",                        -- shown in My Bibles
    marks  = function(html, ctx) …,      -- every verse marker in html, in order:
             -- { s = first byte, e = byte after the marker, verse = n,
             --   chapter = n or nil, book = "JHN" or nil }
             -- (book/chapter may be left out: the core fills them from ctx)
    skip   = { patterns },               -- optional: elements that are not verse
                                         -- text (section headings, note marks…)
    stops  = { strings },                -- optional: where a verse's text must end
                                         -- (the start of a chapter or book)

The core does the rest: which marker starts and ends the selection, the verse
texts, and the reference. Plain Lua: tested without KOReader.
--]]--

local Books = require("biblecompanion_books")

local M = {}
M.Books = Books

-- ------------------------------------------------------------- helpers for formats

function M.unescape(s)
    s = s:gsub("&nbsp;", " "):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&#39;", "'")
    s = s:gsub("&#x(%x+);", function(h) return M.utf8(tonumber(h, 16)) end)
    s = s:gsub("&#(%d+);", function(n) return M.utf8(tonumber(n)) end)
    return (s:gsub("&amp;", "&"))
end

function M.utf8(n)
    if n < 128 then return string.char(n) end
    if n < 2048 then return string.char(192 + math.floor(n / 64), 128 + n % 64) end
    if n < 65536 then
        return string.char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64)
    end
    return string.char(240 + math.floor(n / 262144), 128 + math.floor(n / 4096) % 64,
        128 + math.floor(n / 64) % 64, 128 + n % 64)
end

-- visible text of some HTML: tags gone, entities decoded, spaces collapsed
function M.text(html)
    -- block tags separate words; inline tags don't (L<span>ORD</span> is LORD)
    local s = html:gsub("<(/?)(%a+%d?)[^>]*>", function(_, tag)
        tag = tag:lower()
        return (tag == "p" or tag == "div" or tag == "br" or tag == "li" or tag:match("^h%d$")) and " " or ""
    end)
    s = M.unescape(s):gsub("[\1\2]", ""):gsub("\194\173", "")
    s = s:gsub("\194\160", " "):gsub("%s+", " ")
    return (s:gsub("^ ", ""):gsub(" $", ""))
end

-- "யோவான் 3" -> "JHN", 3 ; "Chapter 3" -> nil, 3 ; "The Gospel According to John" -> "JHN", nil
function M.split_heading(title)
    title = (title or ""):gsub("%s+$", "")
    local name, n = title:match("^(.-)%s*(%d+)$")
    if not name then name = title end
    return name ~= "" and Books.find(name) or nil, tonumber(n)
end

-- ------------------------------------------------------------- placing the selection

-- Letters and digits count; spaces, no-break and zero-width spaces, soft hyphens don't.
-- (KOReader's text and its HTML differ in spaces and line breaks, never in letters.)
local function counts(ch)
    if #ch == 1 then return ch:match("[%w%p]") ~= nil end
    return ch ~= "\194\160" and ch ~= "\194\173" and not ch:match("^\226\128[\139-\143]$")
end

local function units(text)
    local n = 0
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if counts(ch) then n = n + 1 end
    end
    return n
end

--[[ Put "\1" and "\2" into html where the selection starts and ends.
     before: the visible text from the start of html to the selection; selected: the
     selected text. (KOReader gives these separately: one piece of HTML stays whole.) ]]
function M.mark(html, before, selected)
    local want1 = units(before or "")
    local want2 = want1 + units(selected or "")
    local out, n, i, len = {}, 0, 1, #html
    local placed1, placed2 = false, false
    local function place()
        if not placed1 and n >= want1 then out[#out + 1] = "\1"; placed1 = true end
        if placed1 and not placed2 and n >= want2 then out[#out + 1] = "\2"; placed2 = true end
    end
    while i <= len do
        local c = html:sub(i, i)
        if c == "<" then
            local close = html:find(">", i, true) or len
            out[#out + 1] = html:sub(i, close)
            i = close + 1
        else
            -- one character: an entity or a UTF-8 character
            local j
            if c == "&" then j = html:find(";", i, true) end
            local ch, raw
            if j and j - i < 10 then
                raw = html:sub(i, j)
                ch = M.unescape(raw)
            else
                local b = html:byte(i)
                local l = b < 128 and 1 or b < 224 and 2 or b < 240 and 3 or 4
                raw = html:sub(i, i + l - 1)
                ch = raw
            end
            if counts(ch) then place() n = n + 1 end
            out[#out + 1] = raw
            i = i + #raw
        end
    end
    place()
    if not placed1 then out[#out + 1] = "\1" end
    if not placed2 then out[#out + 1] = "\2" end
    return table.concat(out)
end

-- ------------------------------------------------------------- formats

-- the names in a folder (KOReader's lfs, or ls outside KOReader); {} when it is missing
function M.list_dir(dir)
    local names = {}
    local ok, lfs = pcall(require, "libs/libkoreader-lfs")
    if ok and lfs then
        if lfs.attributes(dir, "mode") == "directory" then
            for f in lfs.dir(dir) do names[#names + 1] = f end
        end
    else
        local p = io.popen('ls "' .. dir .. '" 2>/dev/null')
        for f in p:lines() do names[#names + 1] = f end
        p:close()
    end
    return names
end

local FORMATS
function M.formats(dir)
    if FORMATS then return FORMATS end
    FORMATS = {}
    local names = {}
    for _, f in ipairs(M.list_dir(dir or "formats")) do
        if f:match("%.lua$") then names[#names + 1] = f:sub(1, -5) end
    end
    table.sort(names)
    for _, n in ipairs(names) do
        local loaded, fmt = pcall(dofile, (dir or "formats") .. "/" .. n .. ".lua")
        if loaded and type(fmt) == "table" and fmt.marks then
            fmt.id = n
            FORMATS[#FORMATS + 1] = fmt
        end
    end
    return FORMATS
end

-- ctx: { headings = {"The Gospel According to John", "Chapter 3"} } -> adds ctx.book, ctx.chapter
local function fill_ctx(ctx)
    ctx = ctx or {}
    for i = #(ctx.headings or {}), 1, -1 do
        local book, chapter = M.split_heading(ctx.headings[i])
        ctx.book = ctx.book or book
        ctx.chapter = ctx.chapter or chapter
    end
    return ctx
end

local function verse_text(fmt, html, from, to)
    local piece = html:sub(from, to)
    for _, p in ipairs(fmt.skip or {}) do piece = piece:gsub(p, " ") end
    return M.text(piece)
end

-- Try one format. Returns ref or nil, reason.
function M.locate_with(fmt, html, ctx)
    ctx = fill_ctx(ctx)
    local s1, s2 = html:find("\1", 1, true), html:find("\2", 1, true)
    if not (s1 and s2) then return nil, "no selection" end
    local marks = fmt.marks(html, ctx)
    if not marks or #marks == 0 then return nil, "no verse numbers here" end
    -- fill book and chapter from earlier marks or the headings
    local book, chapter = ctx.book, ctx.chapter
    for _, m in ipairs(marks) do
        m.book = m.book or book; book = m.book
        m.chapter = m.chapter or chapter; chapter = m.chapter
    end
    local first, last
    for i, m in ipairs(marks) do
        if m.s <= s1 then first = i end
        if m.s < s2 then last = i end
    end
    -- ctx.first_inside: with no verse number before the selection (the top of a page
    -- with a heading), the first verse that starts inside it
    if not first and ctx.first_inside then
        for i, m in ipairs(marks) do
            if m.s > s1 and m.s < s2 then first, last = i, i break end
        end
    end
    if not first then return nil, "the verse number before the selection is too far back" end
    -- a verse counts only with some of its words selected: a selection dragged to the
    -- end of a line often takes the next verse's number, or starts at a verse's last space
    local function has_words(i, j)
        local t = html:sub(i, j):gsub("<[^>]*>", ""):gsub("[\1\2]", "")
        return t:find("[%w\128-\255]") ~= nil
    end
    while last > first and not has_words(marks[last].e, s2 - 1) do last = last - 1 end
    while first < last and not has_words(s1 + 1, marks[first + 1].s - 1) do first = first + 1 end
    local a, b = marks[first], marks[last]
    if not (a.book and a.chapter) then return nil, "could not tell the book and chapter" end
    if a.book ~= b.book or a.chapter ~= b.chapter then return nil, "select within one chapter" end
    -- end of each verse: the next marker, or a stop (the next chapter or book)
    local stops = {}
    for _, st in ipairs(fmt.stops or {}) do
        local pos = 1
        while true do
            local x = html:find(st, pos, true)
            if not x then break end
            stops[#stops + 1] = x
            pos = x + 1
        end
    end
    table.sort(stops)
    local verses = {}
    for i = first, last do
        local m = marks[i]
        local stop = marks[i + 1] and marks[i + 1].s or #html + 1
        for _, x in ipairs(stops) do
            if x > m.e and x < stop then stop = x break end
        end
        -- the last verse in the HTML (the end of a book): it ends with its paragraph
        if not marks[i + 1] and stop > #html then
            local p_end = html:find("</p>", m.e, true)
            if not p_end then return nil, "the selection is too close to the end of what was read" end
            stop = p_end
        end
        verses[#verses + 1] = { v = m.verse, text = verse_text(fmt, html, m.e, stop - 1) }
    end
    return { book = a.book, chapter = a.chapter, from = a.verse, to = b.verse, verses = verses, format = fmt.id }
end

--[[ Which verses is the selection from? html with "\1"/"\2" marks, ctx headings.
     prefer: the id of the format that worked for this Bible before.
     Returns ref { book, chapter, from, to, verses, format } or nil, reason. --]]
function M.locate(html, ctx, formats, prefer)
    formats = formats or M.formats()
    local order = {}
    for _, f in ipairs(formats) do if f.id == prefer then table.insert(order, 1, f) else order[#order + 1] = f end end
    local reason
    for _, f in ipairs(order) do
        local ref, why = M.locate_with(f, html, ctx and { headings = ctx.headings, first_inside = ctx.first_inside } or nil)
        if ref then return ref end
        -- the reason that matters is from a format that recognised the verse numbers
        if why ~= "no verse numbers here" or not reason then reason = why end
    end
    return nil, reason or "no Bible format matched"
end

-- ------------------------------------------------------------- reading a Bible file

-- "OEBPS/text/../x.html" -> "OEBPS/x.html"
local function join(dir, href)
    local parts = {}
    href = href:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    for p in (dir .. href):gmatch("[^/]+") do
        if p == ".." then parts[#parts] = nil elseif p ~= "." then parts[#parts + 1] = p end
    end
    return table.concat(parts, "/")
end

--[[ The table of contents of an EPUB (its nav, else toc.ncx), as KOReader lists it:
     { { title, depth, xpointer = "OEBPS/x.html#frag" }, … }. read(path) -> the text of
     a file in the EPUB, or nil. --]]
function M.epub_toc(read)
    local opf_path = (read("META-INF/container.xml") or ""):match("full%-path=[\"']([^\"']+)")
    local opf = opf_path and read(opf_path)
    if not opf then return nil end
    local nav, ncx
    for item in opf:gmatch("<item%s[^>]*>") do
        local href = item:match("href=[\"']([^\"']+)")
        if item:find("properties=[\"'][^\"']*nav") then nav = href
        elseif item:find("application/x%-dtbncx%+xml", 1) then ncx = href end
    end
    local file = join(opf_path:match("^(.*/)") or "", nav or ncx or "")
    local text = read(file)
    if not text then return nil end
    local dir, entries, depth, label = file:match("^(.*/)") or "", {}, 0, nil
    for pos, close, tag, attrs, after in text:gmatch("()<(/?)([%w:]+)([^>]*)>()") do
        tag = tag:lower()
        if tag == (nav and "ol" or "navpoint") then
            depth = depth + (close == "/" and -1 or 1)
        elseif nav and tag == "a" and close == "" then
            entries[#entries + 1] = { title = M.text(text:match("^(.-)</a>", after) or ""), depth = depth,
                xpointer = join(dir, attrs:match("href=[\"']([^\"']+)") or "") }
        elseif not nav and tag == "text" and close == "" then
            label = M.text(text:match("^(.-)</text>", after) or "")
        elseif not nav and tag == "content" then
            entries[#entries + 1] = { title = label or "", depth = depth, xpointer = join(dir, attrs:match("src=[\"']([^\"']+)") or "") }
        end
    end
    return entries
end

-- The verses of ref in html (a chapter or book): ref with its verses, or nil, reason
function M.passage(fmt, html, ref)
    local marks = fmt.marks(html, {}) or {}
    local a, b, after
    for i, m in ipairs(marks) do
        if m.chapter == nil or m.chapter == ref.chapter then
            if not a and m.verse == ref.from then a = m end
            if a and (m.verse == ref.to or ref.whole) then b, after = m, marks[i + 1] end
            if b and m.verse == ref.to and not ref.whole then break end
        elseif b then break end
    end
    if not (a and b) then return nil, "verse not found" end
    -- "selected": from the first verse's start to the last verse's end
    local z = after and after.s or html:find("</p>", b.e, true) or #html + 1
    html = html:sub(1, a.e - 1) .. "\1" .. html:sub(a.e, z - 1) .. "\2" .. html:sub(z)
    return M.locate_with(fmt, html, { headings = { Books.name(ref.book, "en") .. " " .. ref.chapter } })
end

-- ref's verses read straight from a Bible's EPUB (read as for epub_toc; toc: its
-- epub_toc, to reuse); nil, reason when not found
function M.read_passage(read, toc, fmt, ref)
    if not toc then return nil, "no table of contents" end
    local start, stop = M.toc_target(toc, ref)
    if not start then return nil, "not in the table of contents" end
    local file, frag = start:match("^([^#]*)#?(.*)$")
    local html = read(file)
    if not html then return nil, "file missing" end
    -- from the chapter's entry to the next one (when in the same file)
    local function at(id)
        local i = id ~= "" and (html:find('id="' .. id .. '"', 1, true) or html:find("id='" .. id .. "'", 1, true))
        return i and html:sub(1, i):match(".*()<")
    end
    local from = at(frag) or 1
    local stop_file, stop_frag = (stop or ""):match("^([^#]*)#?(.*)$")
    local to = (stop_file == file and at(stop_frag)) or #html + 1
    return M.passage(fmt, html:sub(from, to - 1), ref)
end

-- ------------------------------------------------------------- finding a verse

--[[ Where a reference's chapter is in a Bible's table of contents.
     entries: { {title =, depth =, xpointer =}, ... } in order (KOReader's ToC).
     Returns start, stop: the xpointer of the chapter's entry (or of the book's, when
     the contents have no chapters) and of the entry after it (nil at the end), or
     nil when the book is not in the contents. ]]
-- the book and chapter of each contents entry, worked out once per contents list
local parsed_tocs = setmetatable({}, { __mode = "k" })
local function parsed(entries)
    local p = parsed_tocs[entries]
    if not p then
        p = {}
        for i, e in ipairs(entries) do
            local book, chapter = M.split_heading(e.title or "")
            p[i] = { book = book, chapter = chapter }
        end
        parsed_tocs[entries] = p
    end
    return p
end

function M.toc_target(entries, ref)
    local heads = parsed(entries)
    local current, book_i, chapter_i
    for i in ipairs(entries) do
        local book, chapter = heads[i].book, heads[i].chapter
        if book then current = book end
        if (book or current) == ref.book then
            if book == ref.book and not chapter and not book_i then book_i = i end
            if chapter == ref.chapter and not chapter_i then chapter_i = i end
        end
    end
    local i = chapter_i or book_i
    if not i then return nil end
    local depth = entries[i].depth or 1
    for j = i + 1, #entries do
        local e = entries[j]
        if (e.depth or 1) <= depth then
            -- with only a book entry, stop at the next book, not at a sub-entry
            if chapter_i or heads[j].book ~= ref.book then
                return entries[i].xpointer, e.xpointer
            end
        end
    end
    return entries[i].xpointer, nil
end

-- Reasons that more HTML before the selection could fix (the chapter heading or the
-- verse number is further back)
local NEED_MORE = {
    ["could not tell the book and chapter"] = true,
    ["the verse number before the selection is too far back"] = true,
}
function M.wants_more(reason) return NEED_MORE[reason] == true end

-- The first Bible reference written in some text: "John 3:16", "1 Cor. 13:4–7",
-- "Ps 23" (a chapter), "யோவான் 3:16". The book is the longest run of up to four words
-- before a number that names a book exactly. ref or nil.
function M.parse_ref(text)
    text = (text or ""):gsub("\226\128[\147\148]", "-")
    for p in text:gmatch("()%d+") do
        local prev = p > 1 and text:sub(p - 1, p - 1) or " "
        if not prev:match("[%d:%.]") then
            local words = {}
            for w in text:sub(1, p - 1):gmatch("%S+") do words[#words + 1] = w end
            for k = math.min(4, #words), 1, -1 do
                local name = table.concat(words, " ", #words - k + 1):gsub("^[%(%[\"'\226\128\156\152]+", "")
                local book = Books.exact(name)
                if book then
                    local rest = text:sub(p)
                    local c, v, v2 = rest:match("^(%d+)%s*[:%.]%s*(%d+)%s*%-%s*(%d+)")
                    if not c then c, v = rest:match("^(%d+)%s*[:%.]%s*(%d+)") end
                    c = c or rest:match("^%d+")
                    local whole = v == nil -- "Psalm 23": the chapter, from its first verse
                    v = tonumber(v) or 1
                    return { book = book, chapter = tonumber(c), from = v, to = math.max(v, tonumber(v2) or v), whole = whole or nil }
                end
            end
        end
    end
end

-- Lua value -> Lua source (for the My Bibles file)
function M.serialize(v)
    local t = type(v)
    if t == "string" then return string.format("%q", v) end
    if t ~= "table" then return tostring(v) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = "[" .. M.serialize(k) .. "]=" .. M.serialize(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

-- "யோவான் 3:16" / "John 3:16-18"
function M.label(ref, lang)
    if ref.whole then return Books.name(ref.book, lang) .. " " .. ref.chapter end
    local s = Books.name(ref.book, lang) .. " " .. ref.chapter .. ":" .. ref.from
    if ref.to and ref.to ~= ref.from then s = s .. "-" .. ref.to end
    return s
end

-- "ta" if the text is mostly Tamil, else "en"
function M.lang_of(text)
    local ta = select(2, (text or ""):gsub("\224\174", "")) + select(2, (text or ""):gsub("\224\175", ""))
    return ta > 10 and "ta" or "en"
end

return M
