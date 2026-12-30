--[[--
Reflections in KOReader: select part of a verse → "Reflect"; Bible Companion → Reflections
(by book, search, export to Markdown); a verse card shows the reflections on its verse.
Adds methods to the BibleCompanion plugin (main.lua).
--]]--

local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local Menu = require("ui/widget/menu")
local UIManager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local _ = require("gettext")
local T = require("ffi/util").template
local Screen = require("device").screen
local Blitbuffer = require("ffi/blitbuffer")

local Bible = require("biblecompanion_bible")
local Books = require("biblecompanion_books")
local Reflections = require("biblecompanion_reflections")
local Notes = require("biblecompanion_notes")
local Md = require("biblecompanion_md")
local ButtonTable = require("ui/widget/buttontable")
local CenterContainer = require("ui/widget/container/centercontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local ScrollHtmlWidget = require("ui/widget/scrollhtmlwidget")
local TitleBar = require("ui/widget/titlebar")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local function list_dir(d)
    local names = {}
    if lfs.attributes(d, "mode") == "directory" then
        for f in lfs.dir(d) do names[#names + 1] = f end
    end
    return names
end

local function oneline(text, n)
    text = (text or ""):gsub("%s+", " ")
    if #text > n then text = text:sub(1, n):gsub("[\128-\191]+$", ""):gsub("[\192-\255]$", "") .. "…" end
    return text
end

local function items_for(self, list, reopen)
    local items = {}
    for _i, r in ipairs(list) do
        items[#items + 1] = {
            text = self:label(r.ref) .. "  ·  " .. oneline(Md.plain(r.note), 70),
            mandatory = os.date("%d %b", r.updated or r.created),
            callback = function() self:showReflection(r, reopen) end,
        }
    end
    return items
end

return function(BibleCompanion)

function BibleCompanion:reflections()
    if not self.refl then
        self.refl = Reflections.open(self.dir .. "/reflections", { mkdir = function(d) util.makePath(d) end })
    end
    return self.refl
end

-- the language of the open Bible (for labels), English otherwise
function BibleCompanion:lang()
    local bibles, key = self:bibleInfo()
    return key and bibles[key] and bibles[key].lang or "en"
end

function BibleCompanion:label(ref) return Bible.label(ref, self:lang()) end

-- ---------------------------------------------------------------- writing

function BibleCompanion:reflectFromHighlight(hl)
    local text = hl.selected_text and hl.selected_text.text
    local pos0, pos1 = self:takeSelection(hl)
    if not pos0 then return end
    local ref, err = self:refAt(pos0, pos1)
    if not ref then
        UIManager:show(InfoMessage:new{ text = T(_("Could not tell which verse this is: %1."), err) })
        return
    end
    -- writing straight away; the verse's other reflections are its note on the page
    self:editReflection(nil, ref, text)
end

-- the reflections on ref and "New reflection" (straight to writing when there are none)
function BibleCompanion:reflectionsOn(ref, text, anchor)
    local existing = self:reflections():forRef(ref)
    if #existing == 0 then return self:editReflection(nil, ref, text) end
    local function again() self:reflectionsOn(ref, text, anchor) end
    local notes = {}
    for _i, r in ipairs(existing) do
        notes[#notes + 1] = {
            -- a note on a wider passage says which
            text = (r.ref.from ~= ref.from or r.ref.to ~= (ref.to or ref.from)) and (self:label(r.ref) .. " · " .. Md.plain(r.note)) or Md.plain(r.note),
            date = os.date("%d %b %Y", r.updated or r.created),
            callback = function() self:showReflection(r, again) end,
        }
    end
    UIManager:show(Notes:new{
        notes = notes, anchor = anchor,
        on_all = function()
            local menu
            menu = Menu:new{ title = T(_("Reflections on %1"), self:label(ref)), item_table = items_for(self, existing, again),
                is_borderless = true, is_popout = false, covers_fullscreen = true, single_line = true,
                width = Screen:getWidth(), height = Screen:getHeight() }
            UIManager:show(menu)
        end,
    })
end

-- write a new reflection (r = nil: on ref, quoting quote) or edit r
function BibleCompanion:editReflection(r, ref, quote, on_saved)
    ref = r and r.ref or ref
    quote = r and r.quote or quote
    local input
    local function save()
        local note = input:getInputText()
        UIManager:close(input)
        if note:match("^%s*$") then return end
        local saved
        if r then saved = self:reflections():update(r.id, note)
        else saved = self:reflections():add{ ref = ref, quote = quote, note = note, bible = self:bibleKey() } end
        self:refreshMarks()
        if on_saved then on_saved(saved) end
        return saved
    end
    local buttons = { {
        { text = _("Cancel"), id = "close", callback = function() UIManager:close(input) end },
        { text = _("Save"), is_enter_default = true, callback = function()
            local saved = save()
            if saved and not r then UIManager:show(InfoMessage:new{ text = T(_("Reflection on %1 saved."), self:label(ref)), timeout = 1 }) end
        end },
    } }
    -- a new reflection on verses just read: learn them too (with Flashcards)
    if not r and ref.verses and self.ui.flashcards then
        table.insert(buttons[1], 2, { text = _("Save + memorise"), callback = function()
            if save() then self:offerCards(ref, function(specs) self.ui.flashcards:addCards(specs) end) end
        end })
    end
    input = InputDialog:new{
        title = (r and _("Edit reflection · ") or _("Reflect · ")) .. self:label(ref),
        description = quote and quote ~= "" and ("“" .. oneline(quote, 200) .. "”") or nil,
        input = r and r.note or "",
        allow_newline = true,
        fullscreen = true, condensed = true,
        buttons = buttons,
    }
    UIManager:show(input)
    input:onShowKeyboard()
end

-- ---------------------------------------------------------------- reading

-- a reflection as HTML: the quoted words, the note (Markdown), the date
function BibleCompanion:reflectionHtml(r)
    local parts = {}
    if r.quote and r.quote ~= "" then
        parts[#parts + 1] = "<blockquote>“" .. r.quote:gsub("%s+", " "):gsub("&", "&amp;"):gsub("<", "&lt;") .. "”</blockquote>"
    end
    parts[#parts + 1] = Md.html(r.note or "")
    parts[#parts + 1] = '<p class="date">' .. os.date("%Y-%m-%d", r.updated or r.created)
        .. (r.updated and r.created and r.updated ~= r.created and (" · " .. _("edited")) or "") .. "</p>"
    return table.concat(parts, "\n")
end

local CSS = [[
body { margin: 0; line-height: 1.35; }
p { margin: 0 0 0.6em 0; }
ul, ol { margin: 0 0 0.6em 0; padding-left: 1.2em; }
blockquote { margin: 0 0 0.6em 0; padding-left: 0.6em; border-left: 2px solid #888; font-style: italic; }
h3, h4, h5, h6 { margin: 0.4em 0 0.3em 0; }
.date { color: #666; font-size: 0.75em; margin-top: 1em; }
]]

-- a dialog over the page: title, the HTML, a row of buttons; tap outside to close
local function htmlDialog(title, html, buttons)
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local w, pad = math.floor(sw * 0.9), Screen:scaleBySize(12)
    local dialog = InputContainer:new{ dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh } }
    local title_bar = TitleBar:new{ width = w, title = title, with_bottom_line = true,
        close_callback = function() UIManager:close(dialog) end, show_parent = dialog }
    local button_table = ButtonTable:new{ width = w - 2 * pad, buttons = { buttons }, zero_sep = true, show_parent = dialog }
    local body_h = math.floor(sh * 0.65) - title_bar:getHeight() - button_table:getSize().h - 3 * pad
    local body = ScrollHtmlWidget:new{ html_body = html, css = CSS, default_font_size = Screen:scaleBySize(19),
        width = w - 2 * pad, height = body_h, dialog = dialog }
    local frame = FrameContainer:new{ bordersize = Screen:scaleBySize(1), padding = 0, radius = Screen:scaleBySize(8),
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            title_bar,
            VerticalSpan:new{ width = pad },
            HorizontalGroup:new{ HorizontalSpan:new{ width = pad }, body },
            VerticalSpan:new{ width = pad },
            CenterContainer:new{ dimen = Geom:new{ w = w, h = button_table:getSize().h }, button_table },
            VerticalSpan:new{ width = pad },
        },
    }
    dialog[1] = CenterContainer:new{ dimen = dialog.dimen, frame }
    dialog.ges_events = { TapOutside = { GestureRange:new{ ges = "tap", range = dialog.dimen } } }
    function dialog:onTapOutside(_, ges)
        if not ges.pos:intersectWith(frame.dimen) then UIManager:close(self) end
        return true
    end
    function dialog:onClose() UIManager:close(self) return true end
    function dialog:onCloseWidget() UIManager:setDirty(nil, "ui", frame.dimen) end
    function dialog:onShow() UIManager:setDirty(self, "ui", frame.dimen) end
    return dialog
end

-- one reflection: read it, edit, delete, go to its verse. on_change() after an edit or delete
function BibleCompanion:showReflection(r, on_change)
    local viewer
    local function go(fn) UIManager:close(viewer); fn() end
    local buttons = {
        { text = _("Edit"), callback = function() go(function()
            self:editReflection(r, nil, nil, function(saved) if on_change then on_change() end; self:showReflection(saved, on_change) end)
        end) end },
        { text = _("Delete"), callback = function()
            UIManager:show(ConfirmBox:new{
                text = T(_("Delete this reflection on %1?"), self:label(r.ref)), ok_text = _("Delete"),
                ok_callback = function()
                    UIManager:close(viewer); self:reflections():remove(r.id); self:refreshMarks()
                    if on_change then on_change() end
                end,
            })
        end },
    }
    local here = self:bibleKey() and self:bibleInfo()[self:bibleKey()]
    local where = here and { path = self.ui.document.file } or self:bibleOf(r)
    if where then
        buttons[#buttons + 1] = { text = _("Go to verse"), callback = function() go(function()
            if self.reflection_menu then UIManager:close(self.reflection_menu) end
            if here then self:jumpTo(r.ref) else self:openIn(where, r.ref) end
        end) end }
    end
    buttons[#buttons + 1] = { text = _("Close"), callback = function() UIManager:close(viewer) end }
    viewer = htmlDialog(self:label(r.ref), self:reflectionHtml(r), buttons)
    UIManager:show(viewer)
end

-- a Bible to open a reflection in: the one it was written in, else any of My Bibles
function BibleCompanion:bibleOf(r)
    local bibles = self:bibleInfo()
    local b = r.bible and bibles[r.bible]
    if b and b.path and lfs.attributes(b.path, "mode") == "file" then return b end
    for _k, other in pairs(bibles) do
        if other.path and lfs.attributes(other.path, "mode") == "file" then return other end
    end
end

-- ---------------------------------------------------------------- the list

-- Reflections: search, export, then the books (each a list of its reflections)
function BibleCompanion:browseReflections(search)
    local refl = self:reflections()
    local function reopen() self:browseReflections(search) end
    local items = {
        { text = search and T(_("Search: %1"), search) or _("Search…"), callback = function()
            local input
            input = InputDialog:new{ title = _("Search reflections"), input = search or "",
                buttons = { {
                    { text = _("All"), id = "close", callback = function() UIManager:close(input); self:browseReflections() end },
                    { text = _("Search"), is_enter_default = true, callback = function()
                        local q = input:getInputText(); UIManager:close(input); self:browseReflections(q ~= "" and q or nil)
                    end },
                } } }
            UIManager:show(input); input:onShowKeyboard()
        end },
        { text = _("Export to Markdown"), callback = function() self:exportReflections() end, separator = true },
    }
    local total = 0
    if search then
        local found = refl:all(list_dir, search)
        total = #found
        for _i, it in ipairs(items_for(self, found, reopen)) do items[#items + 1] = it end
    else
        for _i, b in ipairs(refl:books(list_dir)) do
            total = total + b.count
            local list = {}
            for _j, r in ipairs(refl:book(b.code)) do list[#list + 1] = r end
            table.sort(list, Reflections.bible_order)
            items[#items + 1] = {
                text = Books.name(b.code, self:lang()), mandatory = tostring(b.count),
                sub_item_table = items_for(self, list, reopen),
            }
        end
    end
    if total == 0 then
        items[#items + 1] = { text = search and _("Nothing found.") or _("No reflections yet: select a verse and choose “Reflect”."), dim = true }
    end
    if self.reflection_menu then UIManager:close(self.reflection_menu) end
    self.reflection_menu = Menu:new{
        title = T(_("Reflections (%1)"), total),
        item_table = items,
        is_borderless = true, is_popout = false, covers_fullscreen = true,
        width = Screen:getWidth(), height = Screen:getHeight(),
        single_line = true,
        close_callback = function() UIManager:close(self.reflection_menu); self.reflection_menu = nil end,
    }
    UIManager:show(self.reflection_menu)
end

-- all reflections as one Markdown file in the home folder
function BibleCompanion:exportReflections()
    local list = self:reflections():all(list_dir)
    if #list == 0 then return UIManager:show(InfoMessage:new{ text = _("No reflections yet.") }) end
    local home = G_reader_settings:readSetting("home_dir") or require("datastorage"):getDataDir()
    local path = home .. "/reflections.md"
    local f = io.open(path, "w")
    if not f then return UIManager:show(InfoMessage:new{ text = T(_("Could not write %1."), path) }) end
    f:write(Reflections.markdown(list, function(ref) return Bible.label(ref, "en") end, function(c) return Books.name(c, "en") end))
    f:close()
    UIManager:show(InfoMessage:new{ text = T(_("%1 reflections written to\n%2"), #list, path) })
end

-- the newest reflection, and one written on this day (month and day) in an earlier year
function BibleCompanion:reflectionHighlights(now)
    local newest, past
    local md, year = os.date("%m-%d", now), tonumber(os.date("%Y", now))
    for _i, r in ipairs(self:reflections():all(list_dir)) do
        if not newest or (r.updated or 0) > (newest.updated or 0) then newest = r end
        local c = r.created or 0
        if os.date("%m-%d", c) == md and tonumber(os.date("%Y", c)) < year then past = r end
    end
    return newest, past
end

function BibleCompanion:onBibleCompanionReflections() self:browseReflections(); return true end

-- ---------------------------------------------------------------- the marks

-- A small note peeking from the left page edge beside each verse you reflected on; tap it for
-- its reflections. Verses are found once per book opened (findVerse) and remembered.
function BibleCompanion:initMarks()
    self.mark_xp, self.mark_rects = {}, {}
    self.ui.view:registerViewModule("biblecompanion_marks", self)
    self.ui:registerTouchZones({ {
        id = "biblecompanion_mark_tap", ges = "tap",
        screen_zone = { ratio_x = 0, ratio_y = 0, ratio_w = 1, ratio_h = 1 },
        overrides = { "readerhighlight_tap", "tap_forward", "tap_backward", "readermenu_tap", "readerconfigmenu_tap" },
        handler = function(ges) return self:onMarkTap(ges) end,
    } })
end

-- start and end (the next verse's start, or ~40 words on) of r's verses, remembered
function BibleCompanion:markSpan(r)
    local span = self.mark_xp[r.id]
    if span == nil then
        local doc = self.ui.document
        local s = self:findVerse(r.ref)
        local e = s and self:findVerse({ book = r.ref.book, chapter = r.ref.chapter, from = r.ref.to + 1 })
        if s and not (e and doc:compareXPointers(s, e) > 0) then
            e = s
            for _i = 1, 40 do e = doc:getNextVisibleWordEnd(e) or e end
        end
        span = s and { s, e } or false
        self.mark_xp[r.id] = span
    end
    return span or nil
end

function BibleCompanion:paintTo(bb, x, y)
    self.mark_rects = {}
    local doc = self.ui.document
    local bibles, key = self:bibleInfo()
    if not (bibles[key] and doc) then return end
    -- the book on screen, from the contents
    local book
    for _i, title in ipairs(self.ui.toc:getFullTocTitleByPage(self.ui:getCurrentPage()) or {}) do
        book = book or Bible.split_heading(title)
    end
    if not book then return end
    local top = doc:getCurrentPos()
    local bottom = top + self.ui.view.visible_area.h
    local w, gap = Screen:scaleBySize(9), Screen:scaleBySize(3)
    for _i, r in ipairs(self:reflections():book(book)) do
        local span = self:markSpan(r)
        if span and doc:getPosFromXPointer(span[1]) <= bottom and doc:getPosFromXPointer(span[2]) >= top then
            local boxes = doc:getScreenBoxesFromPositions(span[1], span[2], true) or {}
            local y0, y1, x0
            for _j, b in ipairs(boxes) do
                y0, y1 = math.min(y0 or b.y, b.y), math.max(y1 or 0, b.y + b.h)
                x0 = math.min(x0 or b.x, b.x)
            end
            if y0 then
                -- a small note peeking from the page edge, beside the verse's first line
                local line_h = boxes[1].h
                local rect = { x = x + math.max(0, x0 - gap - w), y = y + y0, w = w, h = math.min(y1 - y0, math.floor(line_h * 1.3)), ref = r.ref,
                    -- where the verse starts and ends, for the notes' pointer
                    verse = { x = x + boxes[1].x, top = y + y0, bottom = y + y1 } }
                Notes.paper_tab(bb, rect.x, rect.y, rect.w, rect.h)
                table.insert(self.mark_rects, rect)
            end
        end
    end
end

function BibleCompanion:onMarkTap(ges)
    local slack = Screen:scaleBySize(20)
    for _i, m in ipairs(self.mark_rects or {}) do
        if math.abs(ges.pos.x - (m.x + m.w / 2)) <= slack and ges.pos.y >= m.y - slack / 2 and ges.pos.y <= m.y + m.h + slack / 2 then
            self:reflectionsOn(m.ref, nil, m.verse)
            return true
        end
    end
end

function BibleCompanion:refreshMarks()
    if self.mark_xp then UIManager:setDirty(self.ui.dialog, "ui") end
end

end
