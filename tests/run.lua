--[[ Bible Companion tests. Needs LuaJIT, and unzip for the Bible tests.

    luajit tests/run.lua [ta=bsi.epub] [tachapters=...] [kjv=pg10.epub] [nkjv=nkjv.epub]

1. Bibles: the book table, and with real EPUBs selections are traced back to their
   verses by each format (with the verse text), and verses are found in the contents.
2. Reflections: adding, finding by verse, editing, search, Markdown.
--]]

local here = arg[0]:match("^(.*)/tests/[^/]*$") or "."
package.path = here .. "/?.lua;" .. package.path
local failures, checks = 0, 0
local function check(ok, ...)
    checks = checks + 1
    if not ok then failures = failures + 1; print("FAIL", ...) end
end

-- 1. Bibles -------------------------------------------------------------
-- luajit tests/run.lua ta=<BSI Tamil epub> kjv=<Gutenberg KJV epub> nkjv=<NKJV epub>
local Bible = require("biblecompanion_bible")
local Books = require("biblecompanion_books")
local formats = Bible.formats(here .. "/formats")
check(#formats == 4, "formats loaded", #formats)
check(Books.find("யோவான்") == "JHN" and Books.find("The First Epistle General of John") == "1JN"
    and Books.find("The Revelation of Saint John the Divine") == "REV" and Books.find("II Kings") == "2KI", "book names")

local epubs = {}
for _, a in ipairs(arg) do
    local k, v = a:match("^(%w+)=(.+)$")
    if k then epubs[k] = v end
end
local function unzip(epub, pattern)
    local list = io.popen("unzip -Z1 '" .. epub .. "' 2>/dev/null")
    local out = {}
    for name in list:lines() do
        if name:match("%.x?html?$") then
            local f = io.popen("unzip -p '" .. epub .. "' '" .. name .. "'")
            local s = f:read("*a"); f:close()
            if s:find(pattern, 1, true) then out[#out + 1] = s end
        end
    end
    list:close()
    return out
end
-- the HTML around `phrase` (as KOReader would give it: a few pages), with the selection marked
local VERSE_HINT = { 'id="v%d', "%d+:%d+ ", "<b[^>]*>%d+%.", 'class="verse"' }
local function around(epub, phrase, phrase_end, before, after, near)
    -- the occurrence that sits among verses (not in notes or commentary), after `near` if given
    local html, a
    for _, h in ipairs(unzip(epub, near or phrase)) do
        local pos = near and (h:find(near, 1, true) or 1) or 1
        while true do
            local x = h:find(phrase, pos, true)
            if not x then break end
            local ctx = h:sub(math.max(1, x - 1500), x)
            for _, hint in ipairs(VERSE_HINT) do
                if ctx:find(hint) then html, a = h, x break end
            end
            if html then break end
            pos = x + 1
        end
        if html then break end
    end
    if not html then return nil end
    local b = phrase_end and html:find(phrase_end, a, true) or a
    local b_end = b + #(phrase_end or phrase)
    local from = math.max(1, a - (before or 6000))
    return html:sub(from, a - 1) .. "\1" .. html:sub(a, b_end - 1) .. "\2" .. html:sub(b_end, b_end + (after or 12000))
end
local function case(name, epub, phrase, phrase_end, headings, want_label, want_text, opts)
    if not epub then return end
    local html = around(epub, phrase, phrase_end, opts and opts.before, opts and opts.after, opts and opts.near)
    if not html then check(false, name, "phrase not found in the EPUB") return end
    local ref, err = Bible.locate(html, { headings = headings }, formats)
    local got = ref and Bible.label(ref, opts and opts.lang or "en") or ("nil: " .. tostring(err))
    check(got == want_label, name, got)
    if ref and want_text then
        local text = ref.verses[1].text
        check(text:sub(1, #want_text) == want_text, name .. " (text)", text:sub(1, 120))
    end
    return ref
end

-- the table of contents of an EPUB (toc.ncx) as KOReader lists it: title, depth, and
-- the entry's position (here its number) as xpointer
local function toc_of(epub)
    local list = io.popen("unzip -Z1 '" .. epub .. "'")
    local ncx
    for name in list:lines() do if name:match("%.ncx$") then ncx = name end end
    list:close()
    local f = io.popen("unzip -p '" .. epub .. "' '" .. ncx .. "'"); local x = f:read("*a"); f:close()
    local entries, depth = {}, 0
    for tag, rest in x:gmatch("<(/?navPoint)([^>]*)>") do
        if tag == "navPoint" then depth = depth + 1; entries[#entries + 1] = { depth = depth, pending = true }
        else depth = depth - 1 end
    end
    local i = 0
    for label in x:gmatch("<navLabel>%s*<text>(.-)</text>") do
        i = i + 1
        if entries[i] then entries[i].title = Bible.unescape(label); entries[i].xpointer = i end
    end
    return entries
end
local function toc_case(name, epub, ref, want_title, want_next_title)
    if not epub then return end
    local entries = toc_of(epub)
    local start, stop = Bible.toc_target(entries, ref)
    local got = start and entries[start].title or "nil"
    local got_next = stop and entries[stop].title or "end"
    check(got == want_title and (not want_next_title or got_next == want_next_title), name, got, "->", got_next)
end
if epubs.tachapters then
    toc_case("contents, Tamil: John 3", epubs.tachapters, { book = "JHN", chapter = 3, from = 16 }, "யோவான் 3", "யோவான் 4")
    toc_case("contents, Tamil: 1 John 4", epubs.tachapters, { book = "1JN", chapter = 4, from = 8 }, "1 யோவான் 4", "1 யோவான் 5")
    toc_case("contents, Tamil: Revelation 22", epubs.tachapters, { book = "REV", chapter = 22, from = 21 }, "வெளிப்படுத்தின விசேஷம் 22", "end")
end
if epubs.kjv then
    toc_case("contents, KJV (books only): John", epubs.kjv, { book = "JHN", chapter = 3, from = 16 }, "The Gospel According to Saint John", "The Acts of the Apostles")
    toc_case("contents, KJV: Psalms", epubs.kjv, { book = "PSA", chapter = 23, from = 1 }, "The Book of Psalms", "The Proverbs")
end
if epubs.nkjv then
    toc_case("contents, NKJV: John 3", epubs.nkjv, { book = "JHN", chapter = 3, from = 16 }, "Chapter 3", "Chapter 4")
    toc_case("contents, NKJV: Psalm 23", epubs.nkjv, { book = "PSA", chapter = 23, from = 1 }, "PSALM 23", "PSALM 24")
    toc_case("contents, NKJV: 3 John 1", epubs.nkjv, { book = "3JN", chapter = 1, from = 4 }, "Chapter 1")
end

if epubs.ta then
    case("Tamil: part of John 3:16", epubs.ta, "ஒரேபேறான குமாரனை", nil, { "யோவான் 3" },
        "யோவான் 3:16", "தேவன், தம்முடைய ஒரேபேறான குமாரனை", { lang = "ta" })
    case("Tamil: across 3:15-16", epubs.ta, "நித்தியஜீவனை அடையும்படிக்கு, உயர்த்தப்படவேண்டும்", "ஒரேபேறான",
        { "யோவான் 3" }, "யோவான் 3:15-16", nil, { lang = "ta" })
    case("Tamil: Psalm 23:1", epubs.ta, "கர்த்தர் என் மேய்ப்பராயிருக்கிறார்", nil, { "சங்கீதம் 23" },
        "சங்கீதம் 23:1", "கர்த்தர் என் மேய்ப்பராயிருக்கிறார்", { lang = "ta" })
    case("Tamil: Genesis 1:1, no heading given", epubs.ta, "ஆதியிலே தேவன்", nil, {},
        "ஆதியாகமம் 1:1", "ஆதியிலே தேவன் வானத்தையும்", { lang = "ta" })
end
if epubs.kjv then
    case("KJV: John 3:16", epubs.kjv, "loved the world, that he gave", nil, { "The Gospel According to Saint John" }, "John 3:16",
        "For God so loved the world, that he gave his only begotten Son")
    case("KJV: across 3:16-17", epubs.kjv, "loved the world, that he gave", "condemn the world", { "The Gospel According to Saint John" }, "John 3:16-17")
    case("KJV: Psalm 23:1", epubs.kjv, "The LORD is my shepherd", nil, { "The Book of Psalms" }, "Psalms 23:1",
        "The LORD is my shepherd; I shall not want.")
    case("KJV: 1 John 4:8", epubs.kjv, "He that loveth not knoweth not God", nil, { "The First Epistle General of John" }, "1 John 4:8")
    case("KJV: Genesis 1:1, book heading in the HTML", epubs.kjv, "In the beginning God created", nil, {}, "Genesis 1:1",
        "In the beginning God created the heaven and the earth.")
    case("KJV: Revelation 22:21 (last verse)", epubs.kjv, "The grace of our Lord Jesus Christ be with you all. Amen.", nil, { "The Revelation of Saint John the Divine" },
        "Revelation 22:21", "The grace of our Lord Jesus Christ be with you all. Amen.", { near = "22:21 The grace" })
end
-- a selection dragged to a line's end takes the next verse's number: not that verse
do
    local html = '<p class="sl1"><span id="v29001005"><sup>5</sup></span>Wake up and weep,</p>\n'
        .. '<p class="sl1">for the wine is \1gone from your lips.</p>\n'
        .. '<p class="sl1"><span id="v29001006"><sup>6</sup>\2</span>A nation has come up,</p>\n'
        .. '<p class="sl1"><span id="v29001007"><sup>7</sup></span>It has laid waste.</p>'
    local ref = Bible.locate(html, { headings = {} }, formats)
    check(ref and ref.from == 5 and ref.to == 5, "the next verse's number alone is not that verse", ref and (ref.from .. "-" .. ref.to))
    local html2 = '<p><span id="v29001005"><sup>5</sup></span>Wake up and weep,\1 </p>\n'
        .. '<p><span id="v29001006"><sup>6</sup></span>A nation\2 has come up,</p><p><span id="v29001007"><sup>7</sup></span>It.</p>'
    local ref2 = Bible.locate(html2, { headings = {} }, formats)
    check(ref2 and ref2.from == 6 and ref2.to == 6, "nor a verse's last space before the next", ref2 and (ref2.from .. "-" .. ref2.to))
end

-- eBible.org (World English Bible, public domain), as KOReader gives it: ids prefixed, quotes changed
do
    local html = '<div class="psalmlabel" id="_doc_fragment_5_ R129_0"> 29</div><div class="p">'
        .. '<span class="verse" id="_doc_fragment_5_ R129_26">26&#160;</span>Now David the son of Jesse reigned'
        .. '<a href="#FN9" class="noteref">†</a> over all Israel. '
        .. '<span class="verse" id="_doc_fragment_5_ R129_27">27&#160;</span>\1The time\2 that he reigned over Israel was forty years. </div>'
        .. '<DocFragment><ul class="tnav"><li>2 Chronicles</li></ul>'
    local ref = Bible.locate(html, { headings = {} }, formats)
    check(ref and ref.format == "ebible" and ref.book == "1CH" and ref.chapter == 29 and ref.from == 27
        and ref.verses[1].text == "The time that he reigned over Israel was forty years.", "eBible: 1 Chronicles 29:27",
        ref and (ref.book .. ref.chapter .. ":" .. ref.from .. " " .. ref.verses[1].text))
    local ebible = dofile(here .. "/formats/ebible.lua")
    check(ebible.anchor({ book = "1JN", chapter = 4, from = 8 }) == "J14_8" and ebible.anchor({ book = "JHN", chapter = 3, from = 16 }) == "JN3_16",
        "eBible: verse ids")
end
if epubs.web then
    case("WEB: John 3:16", epubs.web, "For God so loved the world", nil, {}, "John 3:16",
        "For God so loved the world, that he gave his only born Son, that whoever believes in him should not perish, but have eternal life.")
    case("WEB: Psalm 23:1 (poetry lines)", epubs.web, "The LORD is my shepherd;", nil, {}, "Psalms 23:1", "The LORD is my shepherd; I shall lack nothing.")
end
if epubs.nkjv then
    case("NKJV: John 3:16", epubs.nkjv, "For God so loved the world", nil, { "The Gospel According to John", "Chapter 3" },
        "John 3:16", "For God so loved the world that He gave His only begotten Son, that whoever believes in Him should not perish but have everlasting life.")
    case("NKJV: across 3:16-17", epubs.nkjv, "For God so loved the world", "did not send His Son", { "The Gospel According to John", "Chapter 3" }, "John 3:16-17")
    case("NKJV: Psalm 23, second line of verse 1", epubs.nkjv, " I shall not ", nil, { "The Book of Psalms", "PSALM 23" }, "Psalms 23:1",
        "The LORD is my shepherd; I shall not want.", { near = 'id="v19023001"' })
    case("NKJV: Genesis 1:1", epubs.nkjv, "God created the heavens", nil, { "The First Book of Moses Called Genesis", "Chapter 1" }, "Genesis 1:1",
        "In the beginning God created the heavens and the earth.", { near = 'id="v01001001"' })
    case("NKJV: Revelation 22:21 (last verse)", epubs.nkjv, "The grace of our Lord", nil, {}, "Revelation 22:21", nil,
        { near = 'id="v66022021"' })
end

-- reading verses straight from a Bible's file (the preview)
do
    local fmt_of = { kjv = "chapter_verse", nkjv = "verse_ids", ta = "numbered_paragraphs", tachapters = "numbered_paragraphs", web = "ebible" }
    local want = {
        kjv = { "Charity suffereth long", "The LORD is my shepherd", "In the beginning God created the heaven" },
        nkjv = { "Love suffers long", "The LORD is my shepherd", "In the beginning God created the heavens" },
        tachapters = { "அன்பு நீடிய சாந்தமும்", "கர்த்தர் என் மேய்ப்பராயிருக்கிறார்", "ஆதியிலே தேவன்" },
        web = { "Love is patient", "The LORD is my shepherd", "In the beginning, God created" },
    }
    local refs = { { book = "1CO", chapter = 13, from = 4, to = 7 }, { book = "PSA", chapter = 23, from = 1, to = 1, whole = true },
        { book = "GEN", chapter = 1, from = 1, to = 1 } }
    for key, texts in pairs(want) do
        local epub = epubs[key]
        if epub then
            local function read(p)
                local h = io.popen("unzip -p '" .. epub .. "' '" .. p:gsub("'", "") .. "' 2>/dev/null"); local t = h:read("*a"); h:close()
                return t ~= "" and t or nil
            end
            local fmt
            for _, f in ipairs(formats) do if f.id == fmt_of[key] then fmt = f end end
            local toc = Bible.epub_toc(read)
            for i, ref in ipairs(refs) do
                local r, why = Bible.read_passage(read, toc, fmt, ref)
                local n = r and #r.verses or 0
                local expect = ref.whole and 6 or (ref.to - ref.from + 1)
                check(r and n == expect and r.verses[1].text:find(texts[i], 1, true), "read from the file:", key, Bible.label(ref, "en"), n, why)
            end
        end
    end
end

-- Markdown in reflections
do
    local Md = require("biblecompanion_md")
    local t = "# Grace\nGod **loved**, *gave*, saves.\n- loved\n  - His Son\n1. first\n> quoted\nAbraham\n └ Isaac\n3 * 4 = 12"
    local plain = Md.plain(t)
    check(plain == "Grace\nGod loved, gave, saves.\n• loved\n  • His Son\n1. first\nquoted\nAbraham\n └ Isaac\n3 * 4 = 12", "Markdown as plain text", plain)
    local html = Md.html(t)
    check(html:find("<h3>Grace</h3>", 1, true) and html:find("<b>loved</b>", 1, true) and html:find("<i>gave</i>", 1, true)
        and html:find("<ul>", 1, true) and html:find('margin%-left:1.2em">His Son') and html:find("<ol>", 1, true)
        and html:find("<blockquote>quoted</blockquote>", 1, true) and html:find("&#160;└ Isaac", 1, true)
        and html:find("3 * 4 = 12", 1, true), "Markdown as HTML", html)
    check(Md.html("a < b & c") == "<p>a &lt; b &amp; c</p>", "HTML escaped")
end

-- Today: the lines for the moment, Easter, the verse of the day
do
    local Today = require("biblecompanion_today")
    local texts = Today.texts(nil)
    local m, d = Today.easter(2026); local m2, d2 = Today.easter(2027); local m3, d3 = Today.easter(2025)
    check(m == 4 and d == 5 and m2 == 3 and d2 == 28 and m3 == 4 and d3 == 20, "Easter", m, d, m2, d2, m3, d3)
    local function first(at, f) f.now = at; return Today.lines(texts, f)[1] end
    local xmas = os.time{ year = 2026, month = 12, day = 25, hour = 9 }
    check(first(xmas, {}).text:find("Christmas"), "Christmas first")
    local sunday = os.time{ year = 2026, month = 12, day = 27, hour = 9 }
    check(first(sunday, { due = 3 }).text:find("Lord's day"), "Sunday")
    local tue = os.time{ year = 2026, month = 12, day = 29, hour = 8 }
    local l = first(tue, { due = 3 })
    check(l.text == "3 verses are waiting for you." and l.mood == "curious", "due line filled", l.text)
    check(first(tue, {}).text:find("morning"), "morning greeting")
    check(first(os.time{ year = 2026, month = 12, day = 29, hour = 23 }, {}).mood == "sleepy", "night")
    local lines = Today.lines(texts, { now = tue, newest = { ref = "John 3:16", days = 1 }, streak = 5, reviewed = true, due = 0 })
    check(lines[1].text == "You wrote on John 3:16 yesterday. Still thinking about it?" and lines[3].text:find("5 days"), "reflected, streak", lines[1].text)
    local good_friday = os.time{ year = 2026, month = 4, day = 3, hour = 9 }
    check(first(good_friday, {}).text:find("finished"), "Good Friday")
    check(Today.fill("{due} verses", {}) == nil, "a line with a missing value is skipped")
    -- the verse: the same all day, a past reflection first, sometimes a verse being learned
    local v1, v2 = Today.verse_ref(texts, tue, {}), Today.verse_ref(texts, tue + 3600, {})
    check(v1 == v2 and Bible.parse_ref(v1), "verse of the day, the same all day", v1)
    local past = { book = "JHN", chapter = 3, from = 16, to = 16 }
    check(Today.verse_ref(texts, tue, {}, past) == past, "a reflection of this day comes first")
    local learned, seen = { { book = "PSA", chapter = 23, from = 1, to = 1 } }, 0
    for k = 0, 29 do if Today.verse_ref(texts, tue + k * 86400, learned) == learned[1] then seen = seen + 1 end end
    check(seen >= 8 and seen <= 12, "a verse being learned about one day in three", seen)
    local bad = {}
    for _, ref in ipairs(texts.verses) do if not Bible.parse_ref(ref) then bad[#bad + 1] = ref end end
    check(#bad == 0, "every listed verse reads as a reference", table.concat(bad, ", "))
    for _, ref in ipairs(texts.which_book) do if not Bible.parse_ref(ref) then bad[#bad + 1] = ref end end
    check(#bad == 0, "every Which book? verse reads as a reference", table.concat(bad, ", "))
    -- talk: a Sunday exchange on Sundays (about half the time), any exchange otherwise
    local seq = 0
    local rand = function(n) seq = seq % 97 + 1; return (seq * 31) % n + 1 end
    local sunday_seen, other_seen = false, false
    math.randomseed(7)
    for _ = 1, 20 do
        local ex = Today.exchange(texts, { now = sunday }, math.random)
        if ex.when == "sunday" then sunday_seen = true elseif ex.when == "any" then other_seen = true end
        check(ex.when == "sunday" or ex.when == "any" or ex.when == "morning", "an exchange fitting Sunday morning", ex.when)
    end
    check(sunday_seen and other_seen, "Sunday's own exchange and general ones")
    local tue_ex = Today.exchange(texts, { now = tue }, rand)
    check(tue_ex.when ~= "sunday" and tue_ex.when ~= "night", "no Sunday or night exchange on a Tuesday morning", tue_ex.when)
    check(Today.lines(texts, { now = tue, due = 2 })[1].key == "due", "a line knows its moment (for its action)")
    -- games
    local ws = Today.who_said(texts, rand)
    check(#ws.answers == 3 and ws.question:find("“", 1, true), "Who said it?")
    local found = false; for _, a in ipairs(ws.answers) do if a == ws.right then found = true end end
    check(found, "the right one is among the answers")
    local codes = {}; for n = 1, 66 do codes[n] = Books.by_number(n) end
    local wb = Today.which_book(texts, rand, codes, function(c) return Books.name(c, "en") end)
    local distinct = {}; for _, a in ipairs(wb.answers) do distinct[a] = true end
    check(wb.ref and wb.right == Books.name(wb.ref.book, "en") and distinct[wb.right] and #wb.answers == 3, "Which book?", wb.right)
    local fv = Today.finish(texts, rand, { "For God so loved the world that he gave his only begotten Son",
        "The LORD is my shepherd I shall not want", "In the beginning God created the heaven and the earth", "Jesus wept" })
    check(fv and #fv.answers == 3 and fv.question:find("Finish the verse", 1, true), "Finish the verse")
    check(Today.finish(texts, rand, { "Jesus wept", "Pray without ceasing" }) == nil, "Finish the verse needs 3 verses")
    -- harder choices: books from the same part of the Bible; endings most like the right one
    local function part(n) for i, edge in ipairs({ 5, 17, 22, 27, 39, 43, 44, 58, 65, 66 }) do if n <= edge then return i end end end
    local number_of = {}; for n, c in ipairs(codes) do number_of[Books.name(c, "en")] = n end
    for _i = 1, 20 do
        local r = Today.which_book(texts, math.random, codes, function(c) return Books.name(c, "en") end)
        local n = number_of[r.right]
        for _, a in ipairs(r.answers) do
            local m = number_of[a]
            if part(m) ~= part(n) and math.abs(m - n) > 2 then check(false, "Which book? wrong answers near the right one", r.right, a) end
        end
    end
    local close = Today.finish(texts, function(k) return 1 end, {
        "For God so loved the world that he gave his only begotten Son that whoever believes",
        "For God sent not his Son into the world to condemn the world but that the world",
        "In the beginning God created the heaven and the earth and the earth was without form",
        "Jesus wept and the Jews said behold how he loved him and some of them said",
        "The LORD is my shepherd I shall not want he maketh me to lie down" })
    check(close and #close.answers == 3, "Finish the verse: endings like the right one")
    -- the wrong endings: the right one with one word changed, so they read as well
    local one = Today.finish(texts, math.random, { "We know that all things work together for good for those who love God, for those who are called according to his purpose." })
    local function words(t) local w = {}; for x in t:gmatch("%S+") do w[#w + 1] = x end; return w end
    local ok = one and #one.answers == 3
    for _, a in ipairs(one and one.answers or {}) do
        if a ~= one.right then
            local r, x, diff = words(one.right), words(a), 0
            for k = 1, math.max(#r, #x) do if r[k] ~= x[k] then diff = diff + 1 end end
            ok = ok and diff == 1
        end
    end
    check(ok, "Finish the verse: one word changed", one and table.concat(one.answers, " / "))
    -- suey starts a game now and then: the teaser, second
    local seen_quiz = false
    for _i = 1, 30 do
        local l = Today.lines(texts, { now = tue }, math.random)
        for k, line in ipairs(l) do if line.key == "quiz" then seen_quiz = k <= 2 end end
    end
    check(seen_quiz, "a quiz teaser among suey's lines")
    for _, w in ipairs(texts.who_said) do
        check(w[2] ~= w[3] and w[2] ~= w[4] and w[3] ~= w[4], "who said: three different people", w[1])
    end
    check(Today.short_title("The King James Version of the Bible") == "KJV" and Today.short_title("The New King James Version (slim)") == "NKJV"
        and Today.short_title("பரிசுத்த வேதாகமம்") == "பரிசுத்த வேதாகமம்", "short Bible titles")
end

-- references written in text
do
    local function r(t) local x = Bible.parse_ref(t); return x and (x.book .. " " .. x.chapter .. ":" .. x.from .. "-" .. x.to) or "nil" end
    local cases = {
        { "John 3:16", "JHN 3:16-16" },
        { "as Paul writes in 1 Cor. 13:4–7, love is patient", "1CO 13:4-7" },
        { "(Rom 8:28)", "ROM 8:28-28" },
        { "read Psalm 23 tonight", "PSA 23:1-1" },
        { "1 John 4:8", "1JN 4:8-8" },
        { "Jn 3.16", "JHN 3:16-16" },
        { "Song of Solomon 2:4", "SNG 2:4-4" },
        { "யோவான் 3:16", "JHN 3:16-16" },
        { "1 யோவான் 4:8-10", "1JN 4:8-10" },
        { "In 2020 we met 3 people", "nil" },
        { "Revelation 22:21", "REV 22:21-21" },
    }
    local bad = {}
    for _, c in ipairs(cases) do if r(c[1]) ~= c[2] then bad[#bad + 1] = c[1] .. " -> " .. r(c[1]) end end
    check(#bad == 0, "references in text:", table.concat(bad, " | "))
end

-- 2. Reflections ---------------------------------------------------------
do
    local R = require("biblecompanion_reflections")
    local dir = os.tmpname(); os.remove(dir)
    local t = 1000
    local refl = R.open(dir, { clock = function() t = t + 60; return t end })
    local a = refl:add{ ref = { book = "JHN", chapter = 3, from = 16, to = 16 }, quote = "God so loved", note = "Love first.", bible = "kjv.epub" }
    refl:add{ ref = { book = "JHN", chapter = 3, from = 14, to = 17 }, quote = "lifted up", note = "The serpent in the wilderness", bible = "nkjv.epub" }
    refl:add{ ref = { book = "GEN", chapter = 1, from = 1, to = 1 }, quote = "ஆதியிலே", note = "Beginnings", bible = "tamil.epub" }
    check(#refl:forRef({ book = "JHN", chapter = 3, from = 16, to = 16 }) == 2, "both reflections on John 3:16 (a passage too)")
    check(#refl:forRef({ book = "JHN", chapter = 3, from = 18, to = 18 }) == 0, "none on 3:18")
    check(io.open(dir .. "/JHN.lua") and io.open(dir .. "/GEN.lua"), "a file per book")
    refl:update(a.id, "Love first. Then life.")
    local again = R.open(dir)
    check(again:get(a.id).note == "Love first. Then life." and again:get(a.id).updated > again:get(a.id).created, "edit, saved")
    local books = again:books()
    check(#books == 2 and books[1].code == "GEN" and books[2].count == 2, "books in Bible order with counts")
    check(#again:all("serpent") == 1 and #again:all("ஆதி") == 1 and #again:all() == 3, "search notes and quotes")
    local md = R.markdown(again:all(), function(r) return Bible.label(r, "en") end, function(c) return Books.name(c, "en") end)
    check(md:find("## Genesis", 1, true) and md:find("### John 3:14%-17") and md:find("> God so loved", 1, true)
        and md:find("## Genesis", 1, true) < md:find("## John", 1, true), "Markdown")
    check(again:remove(a.id) and #R.open(dir):book("JHN") == 1, "remove")
    again:remove(again:all("Beginnings")[1].id)
    check(not io.open(dir .. "/GEN.lua"), "an empty book's file goes")
    -- its verses written again: in the same book, then another
    local moving = R.open(dir)
    local m = moving:add{ ref = { book = "JOL", chapter = 1, from = 5, to = 6 }, quote = "new wine", note = "Why?" }
    moving:setRef(m.id, { book = "JOL", chapter = 1, from = 5, to = 5 })
    local back = R.open(dir)
    check(back:get(m.id) and back:get(m.id).ref.to == 5 and #back:forRef({ book = "JOL", chapter = 1, from = 6 }) == 0, "verses changed")
    local moved = back:setRef(m.id, { book = "AMO", chapter = 2, from = 1, to = 1 })
    local again = R.open(dir)
    check(moved.id:match("^AMO%-") and again:get(moved.id) and again:get(moved.id).note == "Why?" and not again:get(m.id)
        and not io.open(dir .. "/JOL.lua"), "moved to another book (its id and file)", moved.id)
    again:remove(moved.id)
    -- sync: reflections out and back (one removed, one new from another device)
    local fresh = R.open(dir)
    local data = fresh:syncData()
    local left = next(data.records)
    data.records[left] = nil
    data.records["PSA-1-1"] = { id = "PSA-1-1", ref = { book = "PSA", chapter = 23, from = 1, to = 1 }, note = "Shepherd", created = 5, updated = 5 }
    fresh:applySyncData(data)
    local after = R.open(dir)
    check(#after:all() == 1 and after:all()[1].note == "Shepherd" and not io.open(dir .. "/JHN.lua"), "sync: reflections applied", #after:all())
    os.execute("rm -rf '" .. dir .. "'")
end

print(string.format("%d checks, %s", checks, failures == 0 and "all passed" or (failures .. " failed")))
os.exit(failures == 0 and 0 or 1)
