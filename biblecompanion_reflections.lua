--[[--
Reflections: your notes on verses, kept by verse reference (so they show in every
Bible), one file per Bible book: <dir>/<BOOK>.lua (JHN.lua, PSA.lua, …).

A reflection:
    { id, ref = { book, chapter, from, to }, quote = "the words you selected",
      note = "what you wrote", bible = "file it was written in", created, updated }

Plain Lua, tested in tests/run.lua.
--]]--

local Books = require("biblecompanion_books")

local M = {}
M.__index = M

local serialize = require("biblecompanion_bible").serialize

-- opts: clock (os.time), mkdir(dir)
function M.open(dir, opts)
    opts = opts or {}
    return setmetatable({
        dir = dir, cache = {}, n = 0,
        clock = opts.clock or os.time,
        mkdir = opts.mkdir or function(d) os.execute('mkdir -p "' .. d .. '"') end,
    }, M)
end

-- the reflections on one book (loaded once)
function M:book(code)
    if not self.cache[code] then
        local ok, data = pcall(dofile, self.dir .. "/" .. code .. ".lua")
        self.cache[code] = ok and type(data) == "table" and data or {}
    end
    return self.cache[code]
end

function M:save(code)
    local list = self:book(code)
    local path = self.dir .. "/" .. code .. ".lua"
    if #list == 0 then os.remove(path) return end
    self.mkdir(self.dir)
    local f = io.open(path .. ".tmp", "w")
    if not f then return end
    f:write("return ", serialize(list), "\n")
    f:close()
    os.rename(path .. ".tmp", path)
end

-- r = { ref, quote, note, bible }
function M:add(r)
    local now = self.clock()
    self.n = self.n + 1
    local item = {
        id = string.format("%s-%x-%d", r.ref.book, now, self.n),
        ref = { book = r.ref.book, chapter = r.ref.chapter, from = r.ref.from, to = r.ref.to or r.ref.from },
        quote = r.quote, note = r.note, bible = r.bible, created = now, updated = now,
    }
    table.insert(self:book(item.ref.book), item)
    self:save(item.ref.book)
    return item
end

local function find(self, id)
    local code = id:match("^(%w+)%-")
    for i, r in ipairs(self:book(code or "")) do
        if r.id == id then return r, i, code end
    end
end

function M:get(id) return (find(self, id)) end

function M:update(id, note)
    local r, _, code = find(self, id)
    if not r then return nil end
    r.note, r.updated = note, self.clock()
    self:save(code)
    return r
end

-- move a reflection to other verses (another book: its file and the start of its id
-- change with it). Returns it.
function M:setRef(id, ref)
    local r, i, code = find(self, id)
    if not r then return nil end
    table.remove(self:book(code), i)
    r.ref = { book = ref.book, chapter = ref.chapter, from = ref.from, to = ref.to or ref.from }
    if ref.book ~= code then r.id = ref.book .. id:sub(#code + 1) end
    r.updated = self.clock()
    table.insert(self:book(ref.book), r)
    self:save(code)
    if ref.book ~= code then self:save(ref.book) end
    return r
end

function M:remove(id)
    local r, i, code = find(self, id)
    if not r then return false end
    table.remove(self:book(code), i)
    self:save(code)
    return true
end

-- for biblecompanion_sync: every reflection by id
function M:syncData()
    local records = {}
    for _, b in ipairs(self:books()) do
        for _, r in ipairs(self:book(b.code)) do records[r.id] = r end
    end
    return { records = records }
end

-- take synced reflections (replacing these)
function M:applySyncData(data)
    local codes = {}
    for _, b in ipairs(self:books()) do codes[b.code], self.cache[b.code] = true, {} end
    for _, r in pairs(data.records or {}) do
        local code = r.ref and r.ref.book
        if code then
            self.cache[code] = codes[code] and self.cache[code] or {}
            codes[code] = true
            table.insert(self.cache[code], r)
        end
    end
    for code in pairs(codes) do self:save(code) end
end

local function newest_first(a, b) return (a.updated or 0) > (b.updated or 0) end

-- in Bible order: book, chapter, verse, then newest first
local function bible_order(a, b)
    local na, nb = (Books.get(a.ref.book) or {}).number or 99, (Books.get(b.ref.book) or {}).number or 99
    if na ~= nb then return na < nb end
    if a.ref.chapter ~= b.ref.chapter then return a.ref.chapter < b.ref.chapter end
    if a.ref.from ~= b.ref.from then return a.ref.from < b.ref.from end
    return newest_first(a, b)
end
M.bible_order = bible_order

-- reflections on any verse of ref (ranges that overlap), newest first
function M:forRef(ref)
    local out = {}
    for _, r in ipairs(self:book(ref.book)) do
        if r.ref.chapter == ref.chapter and r.ref.from <= (ref.to or ref.from) and r.ref.to >= ref.from then
            out[#out + 1] = r
        end
    end
    table.sort(out, newest_first)
    return out
end

-- the books that have reflections: { { code, count }, … } in Bible order
function M:books()
    local out = {}
    for _, f in ipairs(require("biblecompanion_bible").list_dir(self.dir)) do
        local code = f:match("^(%w+)%.lua$")
        if code and Books.get(code) and #self:book(code) > 0 then out[#out + 1] = { code = code, count = #self:book(code) } end
    end
    table.sort(out, function(a, b) return Books.get(a.code).number < Books.get(b.code).number end)
    return out
end

-- every reflection (in Bible order); with text, those whose note or quote contain it
function M:all(text)
    local out, needle = {}, text and text:lower()
    for _, b in ipairs(self:books()) do
        for _, r in ipairs(self:book(b.code)) do
            if not needle or ((r.note or "") .. " " .. (r.quote or "")):lower():find(needle, 1, true) then
                out[#out + 1] = r
            end
        end
    end
    table.sort(out, bible_order)
    return out
end

-- Markdown of reflections (in Bible order); label(ref) -> "John 3:16"
function M.markdown(list, label, book_name)
    local lines, book = { "# Reflections", "" }, nil
    for _, r in ipairs(list) do
        if r.ref.book ~= book then
            book = r.ref.book
            lines[#lines + 1] = "## " .. book_name(book)
            lines[#lines + 1] = ""
        end
        lines[#lines + 1] = "### " .. label(r.ref) .. "  ·  " .. os.date("%Y-%m-%d", r.updated or r.created)
        lines[#lines + 1] = ""
        if r.quote and r.quote ~= "" then lines[#lines + 1] = "> " .. r.quote:gsub("%s+", " ") ; lines[#lines + 1] = "" end
        lines[#lines + 1] = r.note or ""
        lines[#lines + 1] = ""
    end
    return table.concat(lines, "\n")
end

return M
