--[[--
Bible Companion: your Bibles in KOReader, side by side.

* Knows which verse a selection is from, in any Bible EPUB whose verse style one of
  the files in formats/ describes (see formats/README.md): select a verse, or use the
  verse at the top of the page.
* Open the same verse in another Bible (My Bibles: noticed as you read them).
* With the Simple Flashcards plugin: "Add to flashcards" on a verse makes a verse card
  (reference on the front, the verse with growing gaps on the back), and the card
  offers "Open in Bible".

Data: koreader/settings/biblecompanion/bibles.lua (My Bibles). Nothing of a Bible's
text is stored, except in the cards you make.
--]]--

local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local _ = require("gettext")
local T = require("ffi/util").template

local Archiver = require("ffi/archiver")
local Screen = require("device").screen
local TextViewer = require("ui/widget/textviewer")
local LuaSettings = require("luasettings")
local Bible = require("biblecompanion_bible")
local Sync = require("biblecompanion_sync")

local BibleCompanion = WidgetContainer:extend{
    name = "biblecompanion",
    is_doc_only = false,
}
require("biblecompanion_reflect")(BibleCompanion)

function BibleCompanion:init()
    self.dir = DataStorage:getSettingsDir() .. "/biblecompanion"
    Dispatcher:registerAction("biblecompanion_parallel", {
        category = "none", event = "BibleCompanionParallel", title = _("Bible: this verse in another Bible"), reader = true,
    })
    Dispatcher:registerAction("biblecompanion_reflections", {
        category = "none", event = "BibleCompanionReflections", title = _("Bible: reflections"), general = true,
    })
    Sync.registerActions()
    require("biblecompanion_page").passMenuActions(self.ui) -- (our actions from SimpleUI's Launcher in the drop-down)
    self.ui.menu:registerToMainMenu(self)
    if self.ui.rolling then self:initMarks() end
    -- the "Today" section of SimpleUI's home screen, and suey in its swipe-down panel
    UIManager:nextTick(function()
        require("biblecompanion_today").register(self)
        -- a quick action for SimpleUI (its public API)
        local ok, QA = pcall(require, "features/sui_quickactions")
        if ok and QA and QA.register then
            QA.register{ id = "biblecompanion_reflections", label = _("Reflections"), kind = "dialog",
                icon = "resources/icons/mdlight/edit.svg", execute = function() self:browseReflections() end }
        end
    end)
    if self.ui.highlight then
        -- a reference written in the selection, in any book: "Go to John 3:16"
        self.ui.highlight:addToHighlightDialog("11_go_to_reference", function(this)
            local text = this.selected_text and this.selected_text.text
            local ref = Bible.parse_ref(text)
            return {
                text = ref and T(_("Show %1"), Bible.label(ref, Bible.lang_of(text))) or "",
                show_in_highlight_dialog_func = function() return ref ~= nil and next((self:bibleInfo())) ~= nil end,
                callback = function() this:onClose(); if this.clear then this:clear() end; self:preview(ref) end,
            }
        end)
        self.ui.highlight:addToHighlightDialog("13_reflect", function(this)
            return {
                text = _("Reflect"),
                show_in_highlight_dialog_func = function() return self:bibleInfo()[self:bibleKey() or ""] ~= nil end,
                callback = function() self:reflectFromHighlight(this) end,
            }
        end)
        self.ui.highlight:addToHighlightDialog("12_open_in_bible", function(this)
            return {
                text = _("Open in another Bible"),
                show_in_highlight_dialog_func = function() return #self:otherBibles() > 0 end,
                callback = function() self:parallelFromHighlight(this) end,
            }
        end)
    end
end

-- ---------------------------------------------------------------- My Bibles

-- { settings = { bibles = { [file name] = { format, lang, title, path } } } }
-- My Bibles: { [file name] = { format, lang, title, path } }, in bibles.lua
function BibleCompanion:bibles()
    if not self.bibles_file then
        self.bibles_file = LuaSettings:open(self.dir .. "/bibles.lua")
    end
    return self.bibles_file.data
end

function BibleCompanion:saveBibles()
    util.makePath(self.dir)
    self:bibles()
    self.bibles_file:flush()
end

function BibleCompanion:bibleInfo()
    return self:bibles(), self:bibleKey()
end

-- a Bible's key: its file name
function BibleCompanion:bibleKey()
    return self.ui.document and self.ui.document.file:match("([^/]+)$") or nil
end

-- a Bible format (formats/*.lua) by its id
function BibleCompanion:format(id)
    for _i, f in ipairs(Bible.formats(self:formatsDir())) do if f.id == id then return f end end
end

function BibleCompanion:formatsDir()
    return self.path .. "/formats"
end

-- ---------------------------------------------------------------- reading the selection

local HTML_FLAGS = 0x0000 -- plain HTML of the nodes, with their ids and classes

-- The HTML around the selection, from the page before it to two pages after, as one
-- piece (so no element is cut), with "\1"/"\2" placed where the selection starts/ends.
function BibleCompanion:selectionHTML(pos0, pos1, pages_before)
    local doc = self.ui.document
    local pages = doc:getPageCount()
    local p0, p1 = doc:getPageFromXPointer(pos0), doc:getPageFromXPointer(pos1)
    local from = doc:getPageXPointer(math.max(1, p0 - (pages_before or 1)))
    local to = p1 + 3 <= pages and doc:getPageXPointer(p1 + 3) or nil
    if not to then -- near the end of the book: up to its last word
        to = doc:getNextVisibleWordEnd(pos1) or pos1
        for _ = 1, 400 do
            local nxt = doc:getNextVisibleWordEnd(to)
            if not nxt then break end
            to = nxt
        end
    end
    if doc:compareXPointers(from, pos0) < 0 then from = pos0 end
    local html = doc:getHTMLFromXPointers(from, to, HTML_FLAGS) or ""
    local before = from ~= pos0 and doc:getTextFromXPointers(from, pos0) or ""
    local selected = doc:getTextFromXPointers(pos0, pos1) or ""
    return Bible.mark(html, before, selected)
end

-- The table-of-contents headings at a position, outermost first
-- ("The Gospel According to John", "Chapter 3")
function BibleCompanion:headingsAt(xp)
    local toc = self.ui.toc
    if not toc then return {} end
    local ok, titles = pcall(toc.getFullTocTitleByPage, toc, xp)
    titles = (ok and type(titles) == "table") and titles or {}
    -- the deepest entry too (a chapter, when the full title stops at the book)
    local deepest = toc:getTocTitleByPage(xp)
    if deepest and deepest ~= "" and deepest ~= titles[#titles] then titles[#titles + 1] = deepest end
    return titles
end

-- The verses a range of the open book is from (pos0 before pos1). ref or nil, reason.
function BibleCompanion:refAt(pos0, pos1, first_inside)
    local bibles, key = self:bibleInfo()
    local known = bibles[key]
    local headings = self:headingsAt(pos0)
    local ref, err
    -- a page before the selection is usually enough; read further back only when the
    -- chapter heading or verse number is further away (a Bible without chapters in its
    -- contents, a very long verse)
    for _i, pages_before in ipairs({ 1, 6, 25 }) do
        local html = self:selectionHTML(pos0, pos1, pages_before)
        ref, err = Bible.locate(html, { headings = headings, first_inside = first_inside },
            Bible.formats(self:formatsDir()), known and known.format)
        if ref or not Bible.wants_more(err) then break end
    end
    if ref and (not known or known.format ~= ref.format or not known.path) then self:rememberBible(ref) end
    return ref, err
end

-- The verse at the top of the current page: the one the page starts in, or, when the
-- page starts with a heading, the first verse below it
function BibleCompanion:refOfPage()
    local doc = self.ui.document
    local xp = doc:getXPointer()
    local last = xp
    for _i = 1, 60 do last = doc:getNextVisibleWordEnd(last) or last end
    local ref, err = self:refAt(xp, last, true)
    if not ref then return nil, err end
    ref.to = ref.from
    ref.verses = { ref.verses[1] }
    return ref
end

-- The selection of the highlight dialog, ordered. pos0, pos1 or nil.
function BibleCompanion:takeSelection(hl)
    hl:highlightFromHoldPos()
    local sel = hl.selected_text
    if not (sel and sel.pos0 and sel.pos1) then return nil end
    if not self.ui.rolling then
        hl:onClose()
        UIManager:show(InfoMessage:new{ text = _("Bible Companion works with EPUB Bibles.") })
        return nil
    end
    local pos0, pos1 = sel.pos0, sel.pos1
    if self.ui.document:compareXPointers(pos0, pos1) < 0 then pos0, pos1 = pos1, pos0 end
    hl:onClose()
    if hl.clear then hl:clear() end
    return pos0, pos1
end

-- ---------------------------------------------------------------- the parallel jump

-- My Bibles other than the open book, whose files are still there
function BibleCompanion:otherBibles()
    local out, key = {}, self:bibleKey()
    for _i, b in ipairs(self:availableBibles()) do if b.key ~= key then out[#out + 1] = b end end
    return out
end

function BibleCompanion:parallelFromHighlight(hl)
    local pos0, pos1 = self:takeSelection(hl)
    if not pos0 then return end
    local ref, err = self:refAt(pos0, pos1)
    if not ref then
        UIManager:show(InfoMessage:new{ text = T(_("Could not tell which verse this is: %1."), err) })
        return
    end
    self:chooseBible(ref)
end

function BibleCompanion:onBibleCompanionParallel()
    if not self.ui.rolling then return true end
    local ref, err = self:refOfPage()
    if not ref then
        UIManager:show(InfoMessage:new{ text = T(_("Could not tell which verse this is: %1."), err) })
        return true
    end
    self:chooseBible(ref)
    return true
end

function BibleCompanion:chooseBible(ref)
    local others = self:otherBibles()
    if #others == 0 then
        UIManager:show(InfoMessage:new{ text = _("Open your Bibles once, so Bible Companion knows them.") })
        return
    end
    if #others == 1 then return self:openIn(others[1], ref) end
    local dialog
    local buttons = {}
    for _i, b in ipairs(others) do
        buttons[#buttons + 1] = { { text = b.title, callback = function() UIManager:close(dialog); self:openIn(b, ref) end } }
    end
    buttons[#buttons + 1] = { { text = _("Cancel"), callback = function() UIManager:close(dialog) end } }
    dialog = ButtonDialog:new{ title = T(_("%1 in…"), Bible.label(ref, "en")), buttons = buttons }
    UIManager:show(dialog)
end

-- ---------------------------------------------------------------- the preview

-- My Bibles whose files are there, the open one first
function BibleCompanion:availableBibles()
    local bibles, key = self:bibleInfo()
    local out = {}
    for k, b in pairs(bibles) do
        if b.path and lfs.attributes(b.path, "mode") == "file" then
            out[#out + 1] = { key = k, title = b.title or k, path = b.path, format = b.format, lang = b.lang }
        end
    end
    table.sort(out, function(a, b) return (a.key == key) or (b.key ~= key and a.title < b.title) end)
    return out
end

-- ref's verses read from a Bible's file, without opening it
function BibleCompanion:readPassage(bible, ref)
    local fmt = self:format(bible.format)
    local arc = Archiver.Reader:new()
    if not (fmt and arc:open(bible.path)) then return nil end
    for _entry in arc:iterate() do end -- (the reader learns the file names by walking them)
    local function read(p) return arc:extractToMemory(p) end
    self.tocs = self.tocs or {}
    if self.tocs[bible.path] == nil then self.tocs[bible.path] = Bible.epub_toc(read) or false end
    local ok, r = pcall(Bible.read_passage, read, self.tocs[bible.path] or nil, fmt, ref)
    arc:close()
    return ok and r or nil
end

-- the passage in a popup over the open book: other Bibles, "Go to", Close
function BibleCompanion:preview(ref, bible)
    local list = self:availableBibles()
    if #list == 0 then return UIManager:show(InfoMessage:new{ text = _("Open your Bibles once, so Bible Companion knows them.") }) end
    -- the Bible chosen last time, else the open one, else the first
    if not bible then
        for _i, b in ipairs(list) do if b.key == BibleCompanion.last_preview then bible = b end end
    end
    bible = bible or list[1]
    local r = self:readPassage(bible, ref)
    local lines = {}
    for _i, v in ipairs(r and r.verses or {}) do lines[#lines + 1] = v.v .. "  " .. v.text end
    local viewer
    local row = {}
    for _i, b in ipairs(list) do
        if b.key ~= bible.key and #row < 3 then
            local title = b.title:gsub("^[Tt]he ", "")
            local chars = util.splitToChars(title)
            row[#row + 1] = { text = #chars > 18 and table.concat(chars, "", 1, 16) .. "…" or title,
                callback = function() UIManager:close(viewer); BibleCompanion.last_preview = b.key; self:preview(ref, b) end }
        end
    end
    local buttons = {}
    if #row > 0 then buttons[1] = row end
    buttons[#buttons + 1] = {
        { text = _("Go to"), callback = function()
            UIManager:close(viewer)
            if self.ui.document and bible.path == self.ui.document.file then
                if self.ui.link then self.ui.link:addCurrentLocationToStack() end
                self:jumpTo(ref)
            else
                self:openIn(bible, ref)
            end
        end },
        { text = _("Close"), callback = function() UIManager:close(viewer) end },
    }
    viewer = TextViewer:new{
        title = Bible.label(ref, bible.lang) .. " · " .. bible.title,
        text = #lines > 0 and table.concat(lines, "\n\n") or _("Could not read this passage from the Bible's file; “Go to” opens it."),
        buttons_table = buttons,
        add_default_buttons = false,
        width = math.floor(Screen:getWidth() * 0.9),
        height = math.floor(Screen:getHeight() * 0.6),
    }
    UIManager:show(viewer)
end

-- open another Bible at ref
function BibleCompanion:openIn(bible, ref)
    local target = { book = ref.book, chapter = ref.chapter, from = ref.from, to = ref.to }
    local function after(ui)
        if ui.biblecompanion then ui.biblecompanion:jumpTo(target) end
    end
    if self.ui.document then
        self.ui:switchDocument(bible.path, nil, after)
    else -- from the file browser
        require("apps/reader/readerui"):showReader(bible.path, nil, nil, nil, after)
    end
end

-- where verse ref.from starts in the open book (an xpointer), without moving there;
-- nil, reason when not found
function BibleCompanion:findVerse(ref)
    local doc = self.ui.document
    local bibles, key = self:bibleInfo()
    local fmt = bibles[key] and self:format(bibles[key].format)
    if not fmt then return nil, "unknown" end
    self.ui.toc:fillToc()
    local start, stop = Bible.toc_target(self.ui.toc.toc or {}, ref)
    local xp
    if fmt.anchor then
        -- KOReader names an id after its file section: "#_doc_fragment_59_ v43003016"
        local id = fmt.anchor(ref)
        local n = start and tonumber(start:match("DocFragment%[(%d+)%]"))
        local tries = {}
        if n then for d = -2, 4 do tries[#tries + 1] = n + d end end
        for k = 1, 400 do tries[#tries + 1] = k end
        for _i, k in ipairs(tries) do
            local cand = "#_doc_fragment_" .. k .. "_ " .. id
            local ok, inside = pcall(doc.isXPointerInDocument, doc, cand)
            if ok and inside then xp = cand break end
        end
    elseif fmt.search and start then
        -- the search runs from the document's position: move there quietly and back
        local pos = doc:getCurrentPos()
        doc:gotoXPointer(start)
        local hits = doc:findText(fmt.search(ref), 0, 0, false, nil, false, 30, 0) or {}
        doc:gotoPos(pos)
        for _i, hit in ipairs(hits) do
            local before_stop = not stop or doc:compareXPointers(hit.start, stop) > 0
            local after_start = doc:compareXPointers(start, hit.start) >= 0
            local prev = doc:getPrevVisibleChar(hit.start)
            -- "11." is not verse 1; but a number that starts its own text (after a heading
            -- like "Psalm 23") is a verse number
            local after_digit = prev and not hit.start:match("%.0$")
                and (doc:getTextFromXPointers(prev, hit.start) or ""):match("%d%s*$")
            if before_stop and after_start and not after_digit then xp = hit.start break end
        end
    end
    return xp, stop
end

-- go to ref in the open book; its xpointer when found
function BibleCompanion:jumpTo(ref)
    local xp, why = self:findVerse(ref)
    local where = Bible.label(ref, self:lang())
    if not xp then
        UIManager:show(InfoMessage:new{ text = why == "unknown"
            and T(_("This book isn't known as a Bible yet: cannot find %1."), where)
            or T(_("%1 was not found in this Bible."), where) })
        return false
    end
    self.ui.rolling:onGotoXPointer(xp, xp)
    return xp
end

-- A book that shows verses as one of the formats knows is remembered in My Bibles, with
-- its file, so the parallel jump can open it.
function BibleCompanion:onReaderReady()
    self:noticeBible()
    UIManager:nextTick(function() pcall(self.checkBible, self) end)
end
function BibleCompanion:onCloseDocument() self:noticeBible() end

function BibleCompanion:noticeBible()
    if not (self.ui.rolling and self.ui.document and self.ui.document.file) then return end
    local bibles, key = self:bibleInfo()
    local known = bibles[key]
    if known then
        if known.path ~= self.ui.document.file then known.path = self.ui.document.file; self:saveBibles() end
        return
    end
    local ok, ref = pcall(self.refOfPage, self)
    if ok and ref then self:rememberBible(ref) end
end

-- A book whose contents name many Bible books: try for verses in it (its third book,
-- so not an introduction), which also puts it in My Bibles. When no format finds any,
-- say so, once per book, instead of the Bible features quietly not showing.
function BibleCompanion:checkBible()
    local bibles, key = self:bibleInfo()
    if not (self.ui.rolling and self.ui.toc and key) or bibles[key] then return end
    local warned = G_reader_settings:readSetting("biblecompanion_unknown_bibles") or {}
    if warned[key] then return end
    pcall(self.ui.toc.fillToc, self.ui.toc)
    local seen, n, probe = {}, 0, nil
    for _i, e in ipairs(self.ui.toc.toc or {}) do
        local code = e.title and Bible.Books.find(e.title)
        if code and not seen[code] then
            seen[code], n = true, n + 1
            if n == 3 then probe = e end
        elseif probe and not probe.chapter and e.depth and e.depth > probe.depth then
            probe.chapter = e -- its first chapter, when the contents list chapters
        end
    end
    if n < 10 or not probe then return end
    local doc = self.ui.document
    local at = (probe.chapter or probe).xpointer
    if not at then return end
    -- (to the page after: "next word" only moves on the page on screen)
    local page = doc:getPageFromXPointer(at)
    local last = page < doc:getPageCount() and doc:getPageXPointer(page + 1) or at
    local ok, ref = pcall(self.refAt, self, at, last, true)
    if ok and ref then return end -- known now (refAt keeps it in My Bibles)
    warned[key] = true
    G_reader_settings:saveSetting("biblecompanion_unknown_bibles", warned)
    UIManager:show(InfoMessage:new{ text = T(_([[This looks like a Bible, but Bible Companion can't find its verse numbers, so Reflect, verse cards and the other Bible features won't show in it.

Its layout is not one Bible Companion knows yet (formats/README.md in the plugin folder says how to add one). You can also ask for it at %1]]),
        "github.com/JebinMatthew25/biblecompanion.koplugin/issues") })
end

function BibleCompanion:rememberBible(ref)
    local bibles, key = self:bibleInfo()
    local lang = Bible.lang_of(ref.verses[1] and ref.verses[1].text)
    bibles[key] = { format = ref.format, lang = lang, path = self.ui.document.file,
        title = self.ui.doc_props and self.ui.doc_props.display_title or key }
    self:saveBibles()
    return bibles[key]
end


-- ---------------------------------------------------------------- with Flashcards

-- The card(s) for the selected verses; asks "one card or one per verse" for a passage.
-- Called by Flashcards' "Add to flashcards"; false when the selection is not a verse.
function BibleCompanion:flashcardFromSelection(pos0, pos1, add)
    if not self.ui.rolling then return false end
    local ref = self:refAt(pos0, pos1)
    if not ref then return false end
    self:offerCards(ref, add)
    return true
end

-- verse cards for ref (with its verses): one card, or for a passage, ask: one, or one per verse
function BibleCompanion:offerCards(ref, add)
    local key, lang = self:bibleKey(), self:lang()
    local function spec(r, verses)
        local text = {}
        for _i, v in ipairs(verses) do text[#text + 1] = (#verses > 1 and (v.v .. " ") or "") .. v.text end
        return {
            deck = _("Bible verses"),
            front = Bible.label(r, lang),
            back = table.concat(text, " "),
            gaps = true, small_numbers = #verses > 1,
            source = { plugin = "biblecompanion", bible = key, ref = { book = r.book, chapter = r.chapter, from = r.from, to = r.to } },
            key = key .. ":" .. r.book .. "." .. r.chapter .. "." .. r.from .. "-" .. r.to,
        }
    end
    if ref.to == ref.from then return add({ spec(ref, ref.verses) }) end
    local dialog
    local per_verse = {}
    for _i, v in ipairs(ref.verses) do
        per_verse[#per_verse + 1] = spec({ book = ref.book, chapter = ref.chapter, from = v.v, to = v.v }, { v })
    end
    dialog = ButtonDialog:new{
        title = Bible.label(ref, lang),
        buttons = {
            { { text = _("One card for the passage"), callback = function() UIManager:close(dialog); add({ spec(ref, ref.verses) }) end } },
            { { text = T(_("One card per verse (%1)"), #per_verse), callback = function() UIManager:close(dialog); add(per_verse) end } },
            { { text = _("Cancel"), callback = function() UIManager:close(dialog) end } },
        },
    }
    UIManager:show(dialog)
end

-- "Open in Bible" and its reflections, on a verse card
function BibleCompanion:flashcardActions(card, close)
    local src = card.source or {}
    if not src.ref then return {} end
    local out = {}
    local b = self:bibleOf(src) -- its Bible, or another of My Bibles
    if b then
        out[#out + 1] = { text = T(_("Open in %1"), b.title or "?"),
            callback = function() close(); self:openIn(b, src.ref) end }
    end
    local refl = self:reflections():forRef(src.ref)
    if #refl > 0 then
        out[#out + 1] = { text = T(_("Reflections (%1)"), #refl), callback = function() self:reflectionsOn(src.ref) end }
    end
    return out
end

-- the texts of "Today" (SimpleUI's home screen), copied to the settings folder to edit
function BibleCompanion:customiseToday()
    local path = self.dir .. "/today.lua"
    if lfs.attributes(path, "mode") ~= "file" then
        util.makePath(self.dir)
        require("ffi/util").copyFile(self.path .. "/biblecompanion_today_texts.lua", path)
    end
    UIManager:show(InfoMessage:new{ text = T(_([[Edit suey's lines, the buttons and the verses of the day in:

%1

Any text editor will do (KOReader's own: open the file from the file browser). Changes show the next time the home screen is drawn.]]), path) })
end

-- ---------------------------------------------------------------- menu

-- ---------------------------------------------------------------- cloud sync

function BibleCompanion:onSyncMyDataNow() return Sync.all() end
function BibleCompanion:onSyncMyData() self:sync() end

-- the reflections, merged with the cloud folder's copy (see biblecompanion_sync.lua)
function BibleCompanion:sync()
    local refl = self:reflections()
    Sync.sync{
        ui = self.ui, file = self.dir .. "/cloud/biblecompanion-reflections.lua",
        export = function() return refl:syncData() end,
        import = function(data) refl:applySyncData(data) end,
    }
end

function BibleCompanion:addToMainMenu(menu_items)
    menu_items.biblecompanion = {
        text = _("Bible Companion"),
        sorting_hint = "tools",
        sub_item_table_func = function()
            local items = {
                { text = _("Reflections"), callback = function() self:browseReflections() end },
                { text = _("Today: customise texts"), callback = function() self:customiseToday() end },
                { text = _("Today: a new verse every hour"),
                  checked_func = function() return G_reader_settings:isTrue("biblecompanion_verse_hourly") end,
                  callback = function() G_reader_settings:flipNilOrFalse("biblecompanion_verse_hourly") end },
                { text = _("suey in the swipe-down panel"),
                  checked_func = function() return G_reader_settings:nilOrTrue("biblecompanion_panel_suey") end,
                  callback = function()
                      local on = not G_reader_settings:nilOrTrue("biblecompanion_panel_suey")
                      G_reader_settings:saveSetting("biblecompanion_panel_suey", on)
                      -- SimpleUI's own switch for the critter row of the panel
                      local ok, Row = pcall(require, "modules/critter/sui_panel_row")
                      if ok and Row.setEnabled and on then Row.setEnabled(true) end
                  end, separator = true },
            }
            local bibles = self:bibles()
            local mine = {}
            for k, b in pairs(bibles) do
                mine[#mine + 1] = {
                    text = (b.title or k) .. "  ·  " .. (b.format or "?"),
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        local dialog
                        dialog = ButtonDialog:new{ title = (b.title or k) .. "\n" .. k, buttons = { {
                            { text = _("Rename"), callback = function()
                                UIManager:close(dialog)
                                local input
                                input = InputDialog:new{ title = _("Name of this Bible"), input = b.title or k,
                                    buttons = { {
                                        { text = _("Cancel"), id = "close", callback = function() UIManager:close(input) end },
                                        { text = _("Save"), is_enter_default = true, callback = function()
                                            local name = input:getInputText():gsub("^%s+", ""):gsub("%s+$", "")
                                            UIManager:close(input)
                                            if name ~= "" then b.title = name; self:saveBibles(); touchmenu:updateItems() end
                                        end },
                                    } } }
                                UIManager:show(input); input:onShowKeyboard()
                            end },
                            { text = _("Forget"), callback = function()
                                UIManager:close(dialog)
                                UIManager:show(ConfirmBox:new{
                                    text = T(_("Forget %1 as a Bible? It is noticed again when you read it."), b.title or k),
                                    ok_text = _("Forget"),
                                    ok_callback = function() bibles[k] = nil; self:saveBibles(); touchmenu:backToUpperMenu() end,
                                })
                            end },
                        } } }
                        UIManager:show(dialog)
                    end,
                }
            end
            table.sort(mine, function(x, y) return x.text < y.text end)
            for _i, it in ipairs(mine) do items[#items + 1] = it end
            if #mine == 0 then items[#items + 1] = { text = _("My Bibles: none yet (open a Bible and read a page)"), enabled = false } end
            items[#items].separator = true
            for _i, item in ipairs(Sync.menuItems(self.ui, function() self:sync() end)) do items[#items + 1] = item end
            items[#items].separator = true
            items[#items + 1] = {
                text = _("About"), keep_menu_open = true,
                callback = function()
                    UIManager:show(InfoMessage:new{ text = _([[Bible Companion

Reflections: select part of a verse → “Reflect”. They are kept by verse, so they show in every Bible; browse them by book, search them, or export them to Markdown (gesture: “Bible: reflections”).

My Bibles (above): the Bibles you have read a page of. Select a verse → “Open in another Bible”, or use the gesture “Bible: this verse in another Bible” for the verse at the top of the page.

With the Simple Flashcards plugin, “Add to flashcards” on a verse makes a verse card.

A Bible is recognised by the way it numbers its verses; each style is one small file in the plugin's formats folder.]]) })
                end,
            }
            return items
        end,
    }
end

return BibleCompanion
