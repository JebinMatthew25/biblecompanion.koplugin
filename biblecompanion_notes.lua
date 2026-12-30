--[[--
Reflections on a verse as sticky notes: a sheet over the page with a note per
reflection (newest first, its text readable at once) and a "+ New" note. Tap a note to
open it; tap outside the sheet or the × to close.

    Notes:new{ title = "John 3:16", notes = { { text, date, callback }, … },
               on_new = function() … end }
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
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Screen = require("device").screen
local _ = require("gettext")

local MAX_NOTES = 6 -- with "+ New"; more reflections: the newest, and "All (n)"

-- one note: paper, a strip of tape on top, the text and the date; tap → callback
local function note(w, h, text, date, callback, big)
    local pad = Screen:scaleBySize(10)
    local tape_h = Screen:scaleBySize(10)
    local body = VerticalGroup:new{ align = "left" }
    local date_w = date and TextWidget:new{ text = date, face = Font:getFace("cfont", 13), fgcolor = Blitbuffer.COLOR_DARK_GRAY } or nil
    local text_h = h - 2 * pad - tape_h - (date_w and date_w:getSize().h + pad / 2 or 0)
    table.insert(body, TextBoxWidget:new{
        text = text, width = w - 2 * pad, height = not big and text_h or nil, height_overflow_show_ellipsis = true,
        face = Font:getFace("cfont", big and 22 or 17), alignment = big and "center" or "left",
        bgcolor = Blitbuffer.COLOR_GRAY_E,
    })
    if date_w then
        table.insert(body, VerticalSpan:new{ width = pad / 2 })
        table.insert(body, date_w)
    end
    local paper = FrameContainer:new{
        width = w, height = h, bordersize = Screen:scaleBySize(1), radius = 0,
        padding = pad, padding_top = pad + tape_h / 2,
        background = Blitbuffer.COLOR_GRAY_E,
        big and CenterContainer:new{ dimen = Geom:new{ w = w - 2 * pad, h = h - 2 * pad - tape_h }, body } or body,
    }
    local tape = FrameContainer:new{
        width = math.floor(w / 3), height = tape_h, bordersize = 0, padding = 0,
        background = Blitbuffer.COLOR_GRAY_9,
        VerticalSpan:new{ width = 0 },
    }
    tape.overlap_offset = { math.floor(w / 3), 0 }
    local tile = InputContainer:new{
        dimen = Geom:new{ w = w, h = h },
        OverlapGroup:new{ dimen = Geom:new{ w = w, h = h }, paper, tape },
    }
    tile.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return tile.dimen end } } }
    function tile:onTap() callback(); return true end
    return tile
end

local Notes = InputContainer:extend{
    title = nil,
    notes = nil, -- { { text, date, callback } }
    on_new = nil,
    on_all = nil, -- shown when there are more notes than fit
}

function Notes:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local w = math.floor(sw * 0.92)
    local gap = Screen:scaleBySize(12)
    local cols = sw > sh and 3 or 2
    local nw = math.floor((w - (cols + 1) * gap) / cols)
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
    local grid = VerticalGroup:new{ align = "left" }
    for i = 1, #tiles, cols do
        local row = HorizontalGroup:new{ HorizontalSpan:new{ width = gap } }
        for j = i, math.min(i + cols - 1, #tiles) do
            table.insert(row, tiles[j])
            table.insert(row, HorizontalSpan:new{ width = gap })
        end
        table.insert(grid, VerticalSpan:new{ width = gap })
        table.insert(grid, row)
    end
    table.insert(grid, VerticalSpan:new{ width = gap })
    local sheet = FrameContainer:new{
        bordersize = Screen:scaleBySize(2), padding = 0, radius = Screen:scaleBySize(8),
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            TitleBar:new{ width = w, title = self.title, with_bottom_line = true,
                close_callback = function() UIManager:close(self) end, show_parent = self },
            grid,
        },
    }
    self.sheet = sheet
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self[1] = CenterContainer:new{ dimen = self.dimen, sheet }
    self.ges_events = { TapOutside = { GestureRange:new{ ges = "tap", range = self.dimen } } }
end

function Notes:onTapOutside(_, ges)
    if not (self.sheet.dimen and ges.pos:intersectWith(self.sheet.dimen)) then UIManager:close(self) end
    return true
end

function Notes:onShow() UIManager:setDirty(self, "ui") end
function Notes:onCloseWidget() UIManager:setDirty(nil, "ui", self.sheet.dimen) end

return Notes
