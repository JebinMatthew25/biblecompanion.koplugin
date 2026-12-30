--[[--
Reflections on a verse as sticky notes laid on the page, near the verse, with a little
^ (or \/) pointing at it. Each note is as big as its words: a list stays narrow, a long
paragraph grows wide and short; notes side by side share a height. A tap on a note
opens it; a tap anywhere else closes them all.

    Notes:new{ notes = { { text, date, callback }, … }, on_all = function() … end,
               anchor = { x, top, bottom } }   -- where the verse starts on screen (optional)
--]]--

local Blitbuffer = require("ffi/blitbuffer")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Screen = require("device").screen
local _ = require("gettext")

local INK = Blitbuffer.COLOR_BLACK
local SHADOW = false -- a light shadow at the right and bottom of each note (off: clean lines)

local S = {} -- sizes, scaled to the screen
local function sizes()
    S.pad, S.gap, S.radius = Screen:scaleBySize(10), Screen:scaleBySize(10), Screen:scaleBySize(8)
    S.border, S.shadow, S.caret = math.max(1, Screen:scaleBySize(1)), SHADOW and Screen:scaleBySize(3) or 0, Screen:scaleBySize(10)
    S.margin = Screen:scaleBySize(12)
    S.min_w = Screen:scaleBySize(110)
    S.max_w = Screen:getWidth() - 2 * S.margin - S.shadow
    S.max_text_h = math.floor(Screen:getHeight() * 0.3)
end

local TEXT_FACE, DATE_FACE = Font:getFace("cfont", 17), Font:getFace("cfont", 13)

-- the width a note needs: its longest line, between min_w and max_w
local function natural_width(text, date)
    local w = 0
    for line in ((date and (date .. "\n") or "") .. text .. "\n"):gmatch("(.-)\n") do
        local tw = TextWidget:new{ text = line, face = TEXT_FACE }
        w = math.max(w, tw:getSize().w)
        tw:free()
        if w >= S.max_w then break end
    end
    return math.max(S.min_w, math.min(S.max_w, w + 2 * (S.pad + S.border) + 2))
end

-- the height a note of width w needs
local function natural_height(w, text, date)
    local box = TextBoxWidget:new{ text = text, width = w - 2 * (S.pad + S.border), face = TEXT_FACE }
    local h = math.min(box:getSize().h, S.max_text_h)
    box:free()
    if date then h = h + S.pad / 2 + DATE_FACE.size * 1.4 end
    return math.ceil(h + 2 * (S.pad + S.border))
end

-- a note w × h: white paper with a thin rounded outline
local function note(w, h, text, date, callback)
    local inner = w - 2 * (S.pad + S.border)
    local text_h = h - 2 * (S.pad + S.border) - (date and (S.pad / 2 + DATE_FACE.size * 1.4) or 0)
    local body = VerticalGroup:new{ align = "left",
        TextBoxWidget:new{ text = text, width = inner, height = math.floor(text_h), height_overflow_show_ellipsis = true, face = TEXT_FACE } }
    if date then
        table.insert(body, VerticalSpan:new{ width = S.pad / 2 })
        table.insert(body, TextWidget:new{ text = date, face = DATE_FACE, fgcolor = INK })
    end
    local paper = FrameContainer:new{ width = w, height = h, bordersize = S.border, color = INK, radius = S.radius,
        padding = S.pad, background = Blitbuffer.COLOR_WHITE, body }
    local full = Geom:new{ w = w + S.shadow, h = h + S.shadow }
    local group = OverlapGroup:new{ dimen = full:copy() }
    if SHADOW then
        local shadow = FrameContainer:new{ width = w, height = h, bordersize = 0, padding = 0, radius = S.radius,
            background = Blitbuffer.COLOR_GRAY_B, VerticalSpan:new{ width = 0 } }
        shadow.overlap_offset = { S.shadow, S.shadow }
        table.insert(group, shadow)
    end
    table.insert(group, paper)
    local tile = InputContainer:new{ dimen = full:copy(), group }
    tile.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return tile.dimen end } } }
    function tile:onTap() callback(); return true end
    return tile
end

-- the little ^ (up) or \/ at x on a note's edge; drawn over the note's border
local Caret = Widget:extend{ up = true }
function Caret:getSize() return Geom:new{ w = 2 * S.caret + 2 * S.border, h = S.caret + S.border } end
function Caret:paintTo(bb, x, y)
    local c, b = S.caret, S.border
    local cx = x + c + b
    for i = 0, c - 1 do
        local row = self.up and (y + i) or (y + c + b - 1 - i)
        bb:paintRect(cx - i, row, 2 * i + 1, 1, Blitbuffer.COLOR_WHITE)
        bb:paintRect(cx - i - b, row, b, 1, INK)
        bb:paintRect(cx + i + 1, row, b, 1, INK)
    end
    -- open the note's border under the caret
    bb:paintRect(cx - c + 1, self.up and (y + c) or y, 2 * c - 1, b, Blitbuffer.COLOR_WHITE)
end

local Notes = InputContainer:extend{
    notes = nil, -- { { text, date, callback } }
    on_all = nil, -- shown when there are more notes than fit
    anchor = nil, -- { x, top, bottom } of the verse on screen
}

function Notes:init()
    sizes()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local room_h = math.floor(sh * 0.6)
    -- the notes, each as big as its words, in rows while they fit
    local rows, row, row_w, total_h = {}, {}, 0, 0
    local function close_row()
        if #row == 0 then return end
        local h = 0
        for _, it in ipairs(row) do h = math.max(h, it.h) end
        rows[#rows + 1] = { items = row, w = row_w, h = h }
        total_h = total_h + h + S.gap + S.shadow
        row, row_w = {}, 0
    end
    local function add(item)
        if row_w > 0 and row_w + S.gap + item.w > S.max_w then close_row() end
        row_w = row_w + (row_w > 0 and S.gap or 0) + item.w
        row[#row + 1] = item
    end
    for i, n in ipairs(self.notes) do
        local w = natural_width(n.text, n.date)
        local item = { w = w, h = natural_height(w, n.text, n.date), n = n }
        if i > 1 and self.on_all and total_h + item.h > room_h then
            local text = string.format(_("All %d…"), #self.notes)
            local aw = natural_width(text)
            add({ w = aw, h = natural_height(aw, text), n = { text = text, callback = self.on_all } })
            break
        end
        add(item)
    end
    close_row()
    total_h = total_h - S.gap - S.shadow
    -- one block with a straight right edge: each row's last note reaches the widest row
    local block_w = 0
    for _, rw in ipairs(rows) do block_w = math.max(block_w, rw.w) end
    for _, rw in ipairs(rows) do
        local last = rw.items[#rw.items]
        last.w = last.w + (block_w - rw.w)
        rw.w = block_w
    end

    -- below the verse (^), else above it (\/), else in the middle
    local a, y0, up = self.anchor, nil, nil
    if a then
        if a.bottom + S.caret + total_h + S.margin <= sh then
            y0, up = a.bottom + S.caret, true
        elseif a.top - S.caret - total_h - S.shadow >= S.margin then
            y0, up = a.top - S.caret - total_h - S.shadow, false
        else
            a = nil
        end
    end
    y0 = y0 or math.floor((sh - total_h) / 2)

    local group = OverlapGroup:new{ dimen = Geom:new{ w = sw, h = sh } }
    local caret_row = a and (up and 1 or #rows)
    -- the block moves (as a whole) toward the verse
    local block_x = S.margin
    if a then block_x = math.max(S.margin, math.min(a.x - S.caret * 3, sw - S.margin - S.shadow - block_w)) end
    local y = y0
    for r, rw in ipairs(rows) do
        local x = block_x
        for _, it in ipairs(rw.items) do
            local n = it.n
            local tile = note(it.w, rw.h, n.text, n.date, function() UIManager:close(self); n.callback() end)
            tile.overlap_offset = { x, y }
            table.insert(group, tile)
            it.x = x
            x = x + it.w + S.gap
        end
        if r == caret_row then
            -- on the note under the verse's start, or the nearest one
            local target = rw.items[1]
            for _, it in ipairs(rw.items) do if a.x >= it.x then target = it end end
            local lo, hi = target.x + S.radius + S.caret, target.x + target.w - S.radius - S.caret
            local cx = math.max(lo, math.min(a.x, hi))
            local caret = Caret:new{ up = up }
            caret.overlap_offset = { cx - S.caret - S.border, up and (y - S.caret) or (y + rw.h - S.border) }
            table.insert(group, caret)
        end
        y = y + rw.h + S.gap + S.shadow
    end
    self.area = Geom:new{ x = 0, y = y0 - S.caret, w = sw, h = total_h + 2 * S.caret + S.shadow + S.border }
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self[1] = group
    self.ges_events = { TapOutside = { GestureRange:new{ ges = "tap", range = self.dimen } } }
end

function Notes:onTapOutside()
    UIManager:close(self)
    return true
end

function Notes:onShow() UIManager:setDirty(self, "ui", self.area) end
function Notes:onCloseWidget() UIManager:setDirty(nil, "ui", self.area) end

-- the small note peeking from the page edge beside a verse: a soft rounded tab
function Notes.paper_tab(bb, x, y, w, h)
    bb:paintRoundedRect(x, y, w, h, Blitbuffer.COLOR_GRAY_B, math.floor(w / 2))
end

return Notes
