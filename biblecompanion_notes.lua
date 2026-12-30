--[[--
Reflections on a verse as sticky notes laid on the page: a note per reflection
(newest first, its text readable at once). Tap a note to
open it; a tap anywhere else closes them all.

    Notes:new{ notes = { { text, date, callback }, … }, on_all = function() … end }
--]]--

local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Screen = require("device").screen
local _ = require("gettext")

local Widget = require("ui/widget/widget")

local MAX_NOTES = 6 -- more reflections: the newest, and "All (n)"

-- note paper: pale yellow on a colour screen, a soft gray on e-ink; the fold is darker
local function paper()
    if Screen:isColorEnabled() then
        return Blitbuffer.ColorRGB32(0xFF, 0xF1, 0xA6, 0xFF), Blitbuffer.ColorRGB32(0xE6, 0xD3, 0x7A, 0xFF)
    end
    return Blitbuffer.COLOR_GRAY_E, Blitbuffer.COLOR_GRAY_B
end

-- A folded corner (the bottom right of a note): paints the page colour over the
-- corner and the fold under it.
local Fold = Widget:extend{ size = 0 }
function Fold:getSize() return Geom:new{ w = self.size, h = self.size } end
function Fold:paintTo(bb, x, y)
    local _paper, fold = paper()
    for i = 0, self.size - 1 do
        bb:paintRect(x + self.size - i, y + i, i, 1, Blitbuffer.COLOR_WHITE) -- cut corner
        bb:paintRect(x, y + i, self.size - i, 1, fold) -- the fold
    end
end

local paper_tab
-- Draws a small note peeking from the page edge at (x, y), w × h, folded at the top.
paper_tab = function(bb, x, y, w, h)
    -- a shade deeper than a note's paper, so it shows on the white page
    local p, edge = Blitbuffer.COLOR_GRAY_C, Blitbuffer.COLOR_GRAY_7
    if Screen:isColorEnabled() then
        p, edge = Blitbuffer.ColorRGB32(0xF7, 0xD9, 0x4C, 0xFF), Blitbuffer.ColorRGB32(0xB8, 0x9A, 0x2E, 0xFF)
    end
    bb:paintRect(x, y, w, h, p)
    bb:paintRect(x, y + h - 1, w, 1, edge)
    -- the folded top corner
    local f = math.min(w, math.floor(h / 3))
    for i = 0, f - 1 do
        bb:paintRect(x + w - f + i, y + i, f - i, 1, Blitbuffer.COLOR_WHITE)
        bb:paintRect(x + w - f, y + i, i + 1, 1, edge)
    end
end

-- one note: paper, a strip of tape on top, the text and the date; tap → callback
local function note(full_w, full_h, text, date, callback, big)
    -- the paper, and a soft shadow at the right and bottom that lifts it off the page
    local sh = Screen:scaleBySize(3)
    local w, h = full_w - sh, full_h - sh
    local pad = Screen:scaleBySize(10)
    local tape_h = Screen:scaleBySize(10)
    local body = VerticalGroup:new{ align = "left" }
    local date_w = date and TextWidget:new{ text = date, face = Font:getFace("cfont", 13), fgcolor = Blitbuffer.COLOR_DARK_GRAY } or nil
    local text_h = h - 2 * pad - tape_h - (date_w and date_w:getSize().h + pad / 2 or 0)
    table.insert(body, TextBoxWidget:new{
        text = text, width = w - 2 * pad, height = not big and text_h or nil, height_overflow_show_ellipsis = true,
        face = Font:getFace("cfont", big and 22 or 17), alignment = big and "center" or "left",
        bgcolor = paper(),
    })
    if date_w then
        table.insert(body, VerticalSpan:new{ width = pad / 2 })
        table.insert(body, date_w)
    end
    local bg = paper()
    local sheet = FrameContainer:new{
        width = w, height = h, bordersize = 0, radius = 0,
        padding = pad, padding_top = pad + tape_h / 2,
        background = bg,
        big and CenterContainer:new{ dimen = Geom:new{ w = w - 2 * pad, h = h - 2 * pad - tape_h }, body } or body,
    }
    local tape = FrameContainer:new{
        width = math.floor(w / 3), height = tape_h, bordersize = 0, padding = 0,
        background = Blitbuffer.COLOR_GRAY_D,
        VerticalSpan:new{ width = 0 },
    }
    tape.overlap_offset = { math.floor(w / 3), 0 }
    local f = Screen:scaleBySize(22)
    local fold = Fold:new{ size = f }
    fold.overlap_offset = { w - f, h - f }
    local shadow = FrameContainer:new{ width = w, height = h, bordersize = 0, padding = 0,
        background = Blitbuffer.COLOR_GRAY_9, VerticalSpan:new{ width = 0 } }
    shadow.overlap_offset = { sh, sh }
    local tile = InputContainer:new{
        dimen = Geom:new{ w = full_w, h = full_h },
        OverlapGroup:new{ dimen = Geom:new{ w = full_w, h = full_h }, shadow, sheet, tape, fold },
    }
    tile.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return tile.dimen end } } }
    function tile:onTap() callback(); return true end
    return tile
end

local Notes = InputContainer:extend{
    notes = nil, -- { { text, date, callback } }
    on_new = nil,
    on_all = nil, -- shown when there are more notes than fit
}

function Notes:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local w = math.floor(sw * 0.9)
    local gap = Screen:scaleBySize(14)
    local cols = sw > sh and 3 or 2
    local nw = math.floor((w - (cols - 1) * gap) / cols)
    local nh = math.floor(nw * 0.85)
    -- the tiles: notes, then "All (n)" when needed, then "+ New"
    local tiles = {}
    local room = MAX_NOTES - 1 - (#self.notes > MAX_NOTES - 1 and 1 or 0)
    for i = 1, math.min(#self.notes, room) do
        local n = self.notes[i]
        tiles[#tiles + 1] = note(nw, nh, n.text, n.date, function() UIManager:close(self); n.callback() end)
    end
    if #self.notes > room and self.on_all then
        tiles[#tiles + 1] = note(nw, nh, string.format(_("All %d…"), #self.notes), nil, function() UIManager:close(self); self.on_all() end, true)
    end
    if self.on_new then
        tiles[#tiles + 1] = note(nw, nh, _("+ New"), nil, function() UIManager:close(self); self.on_new() end, true)
    end
    -- the notes alone on the page: no frame, no heading
    local grid = VerticalGroup:new{ align = "left" }
    for i = 1, #tiles, cols do
        local row = HorizontalGroup:new{}
        for j = i, math.min(i + cols - 1, #tiles) do
            if j > i then table.insert(row, HorizontalSpan:new{ width = gap }) end
            table.insert(row, tiles[j])
        end
        if i > 1 then table.insert(grid, VerticalSpan:new{ width = gap }) end
        table.insert(grid, row)
    end
    -- plain white behind the notes (no border, no heading), so the page's letters
    -- don't peek between them
    local side = math.floor((sw - grid:getSize().w) / 2)
    self.grid = FrameContainer:new{ bordersize = 0, padding = gap, padding_left = side, padding_right = side,
        radius = 0, background = Blitbuffer.COLOR_WHITE, grid }
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self[1] = CenterContainer:new{ dimen = self.dimen, self.grid }
    -- a tap that no note took: close them all
    self.ges_events = { TapOutside = { GestureRange:new{ ges = "tap", range = self.dimen } } }
end

function Notes:onTapOutside()
    UIManager:close(self)
    return true
end

function Notes:onShow() UIManager:setDirty(self, "ui", self.grid.dimen) end
function Notes:onCloseWidget() UIManager:setDirty(nil, "ui", self.grid.dimen) end

Notes.paper_tab = paper_tab
return Notes
