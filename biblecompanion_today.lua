--[[--
"Today": a section for SimpleUI's home screen (when SimpleUI is installed).

    ╭ suey ╮ ( a line for the moment: tap suey for the next )
    Psalm 23:1 · The LORD is my shepherd; I shall not want.     tap: the verse popup
    [ Review 3 ]  [ Reflect ]  [ Sing ]

suey's pictures and mood are SimpleUI's own (its critter code, used as it is); the
words are ours, in biblecompanion_today_texts.lua, which the user can replace in
koreader/settings/biblecompanion/today.lua. Without SimpleUI's critter parts the
line shows in a plain box.

The choosing (Today.lines, Today.verse_ref, Today.easter) is plain Lua, tested in
tests/run.lua; Today.module() is the SimpleUI section.
--]]--

local Today = {}

-- ---------------------------------------------------------------- texts

-- the default texts, with the user's file over them (a part left out keeps its default)
function Today.texts(user_path)
    local texts = dofile((debug.getinfo(1, "S").source:match("^@(.*/)") or "./") .. "biblecompanion_today_texts.lua")
    local chunk = user_path and loadfile(user_path, "t", {})
    local ok, user = false, nil
    if chunk then ok, user = pcall(chunk) end
    if ok and type(user) == "table" then
        for k, v in pairs(user) do texts[k] = v end
    end
    return texts
end

-- "{due} verses" with vars; nil when a value is missing
function Today.fill(text, vars)
    local missing = false
    local out = text:gsub("{(%w+)}", function(k)
        if vars[k] == nil then missing = true return "" end
        return tostring(vars[k])
    end)
    return not missing and out or nil
end

-- Easter Sunday of a year (the Gregorian computus): month, day
function Today.easter(y)
    local a, b, c = y % 19, math.floor(y / 100), y % 100
    local d, e = math.floor(b / 4), b % 4
    local f = math.floor((b + 8) / 25)
    local g = math.floor((b - f + 1) / 3)
    local h = (19 * a + b - d - g + 15) % 30
    local i, k = math.floor(c / 4), c % 4
    local l = (32 + 2 * e + 2 * i - h - k) % 7
    local m = math.floor((a + 11 * h + 22 * l) / 451)
    local month = math.floor((h + l - 7 * m + 114) / 31)
    return month, (h + l - 7 * m + 114) % 31 + 1
end

--[[ suey's lines for now, in order (the first is shown; a tap shows the next).
     facts: now, due, streak, reviewed (today), days_away, newest = { ref, days },
     past = { ref }, song. Returns { { text, mood }, … } ]]
function Today.lines(texts, facts)
    local t = os.date("*t", facts.now)
    local moments = {}
    local function add(key) moments[#moments + 1] = key end
    local em, ed = Today.easter(t.year)
    local easter = os.time{ year = t.year, month = em, day = ed, hour = 12 }
    local today = os.time{ year = t.year, month = t.month, day = t.day, hour = 12 }
    if t.month == 12 and t.day == 25 then add("christmas") end
    if today == easter - 2 * 86400 then add("good_friday") end
    if today == easter then add("easter") end
    if t.month == 1 and t.day == 1 then add("new_year") end
    if facts.past then add("on_this_day") end
    if (facts.days_away or 0) >= 3 then add("back") end
    if t.wday == 1 then add("sunday") end
    if facts.due == 1 and texts.due_one then add("due_one") elseif (facts.due or 0) > 0 then add("due") end
    if facts.newest and facts.newest.days <= 1 then add("reflected") end
    if (facts.streak or 0) >= 3 then add("streak") end
    if facts.reviewed and (facts.due or 0) == 0 then add("done") end
    add(t.hour < 5 and "night" or t.hour < 12 and "morning" or t.hour < 17 and "afternoon" or t.hour < 21 and "evening" or "night")
    local vars = {
        due = facts.due, streak = facts.streak, days = facts.days_away, song = facts.song,
        ref = (facts.past or facts.newest or {}).ref,
        when = facts.newest and (facts.newest.days == 0 and "today" or "yesterday"),
    }
    local out = {}
    for _, key in ipairs(moments) do
        local list = texts[key]
        if type(list) == "string" then list = { list } end
        for _, line in ipairs(type(list) == "table" and list or {}) do
            local text = Today.fill(type(line) == "table" and line[1] or line, key == "reflected" and
                { ref = facts.newest.ref, when = vars.when } or vars)
            if text then out[#out + 1] = { text = text, mood = type(line) == "table" and line.mood or nil } end
        end
    end
    return out
end

--[[ The verse of the day: a reflection of this day in an earlier year, else on some
     days a verse being learned, else one of texts.verses; the same all day.
     Returns a reference text ("Psalm 23:1") or a ref table. ]]
function Today.verse_ref(texts, now, learning, past)
    if past then return past end
    local day = math.floor((now + 19800) / 86400) -- whole days (any fixed offset will do)
    if learning and #learning > 0 and day % 3 == 0 then return learning[day % #learning + 1] end
    local list = texts.verses or {}
    if #list == 0 then return nil end
    return list[(day * 7919) % #list + 1]
end

-- ---------------------------------------------------------------- the section

-- tier of SimpleUI's mood score → suey's picture
local TIER_MOOD = { grumpy = "sad", meh = "neutral", okay = "neutral", happy = "happy", radiant = "love" }

function Today.module(plugin)
    local Blitbuffer = require("ffi/blitbuffer")
    local Button = require("ui/widget/button")
    local DataStorage = require("datastorage")
    local Font = require("ui/font")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local Geom = require("ui/geometry")
    local GestureRange = require("ui/gesturerange")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local InputContainer = require("ui/widget/container/inputcontainer")
    local TextBoxWidget = require("ui/widget/textboxwidget")
    local UIManager = require("ui/uimanager")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local lfs = require("libs/libkoreader-lfs")
    local Screen = require("device").screen
    local Bible = require("biblecompanion_bible")
    local _ = require("gettext")

    -- SimpleUI's critter parts, when they are there
    local function try(name) local ok, m = pcall(require, name); return ok and m or nil end
    local Sprite, Bubble, Mood = try("modules/critter/sui_sprite"), try("modules/critter/sui_bubble"), try("modules/critter/sui_mood")
    local Paths = try("infra/sui_paths")

    local M = {
        id = "biblecompanion_today", name = _("Today (Bible Companion)"), category = "extras",
        enabled_key = "biblecompanion_today_enabled", default_on = true,
    }
    local user_texts = DataStorage:getSettingsDir() .. "/biblecompanion/today.lua"
    local ROW_H, GAP, VERSE_FONT, BTN_H = Screen:scaleBySize(96), Screen:scaleBySize(8), 17, Screen:scaleBySize(40)
    local verse_h = 2 * Font:getFace("cfont", VERSE_FONT).size * 1.4

    function M.getHeight() return math.floor(ROW_H + GAP + verse_h + GAP + BTN_H) end

    local function ui() return plugin.ui end
    local function cards() local f = ui().flashcards; return f and f:getStore() end
    local function songs() return ui().christiansongs end

    -- what is true today
    local function facts(texts)
        local now = os.time()
        local f = { now = now }
        local store = cards()
        if store then
            local st = store:stats()
            f.due, f.streak, f.reviewed = st.due, st.streak, st.today > 0
            local last, today = nil, os.date("%Y-%m-%d", now)
            for day in pairs(store.days) do if day < today and (not last or day > last) then last = day end end
            if last and st.today == 0 then
                local y, m, d = last:match("(%d+)-(%d+)-(%d+)")
                f.days_away = math.floor((now - os.time{ year = y, month = m, day = d, hour = 12 }) / 86400)
            end
        end
        local newest, past = plugin:reflectionHighlights(now)
        if newest then
            f.newest = { ref = Bible.label(newest.ref, "en"), days = math.floor((now - (newest.updated or 0)) / 86400) }
        end
        if past then f.past = { ref = Bible.label(past.ref, "en"), r = past } end
        return f
    end

    -- suey rejoices with you: SimpleUI's mood rises once a day for study and for writing
    local function reward(f)
        if not Mood then return end
        local day = os.date("%Y-%m-%d")
        local done = G_reader_settings:readSetting("biblecompanion_today_reward") or {}
        if done.day ~= day then done = { day = day } end
        local gain = 0
        if f.reviewed and not done.reviewed then done.reviewed, gain = true, gain + 6 end
        if f.newest and f.newest.days == 0 and not done.reflected then done.reflected, gain = true, gain + 4 end
        if gain > 0 then pcall(function() Mood.write(Mood.reward(Mood.read(), gain)) end) end
        G_reader_settings:saveSetting("biblecompanion_today_reward", done)
    end

    local function critterImage(texts, mood)
        if not (Sprite and Paths) then return nil end
        local name = texts.critter or "suey"
        for _, dir in ipairs({ DataStorage:getSettingsDir() .. "/simpleui/sui_critters/" .. name,
                Paths.getPluginDir() .. "modules/critter/assets/" .. name }) do
            for _, m in ipairs({ mood, "neutral" }) do
                local path = dir .. "/" .. m .. ".png"
                if lfs.attributes(path, "mode") == "file" then
                    local ok, s = pcall(Sprite.new, Sprite, { path = path, max_w = ROW_H, max_h = ROW_H, shadow = true })
                    if ok then return s end
                end
            end
        end
    end

    -- the verse of the day, read from one of your Bibles (the same all day)
    local cache = {}
    local function verseOfDay(texts, f)
        local day = os.date("%Y-%m-%d")
        if cache.day == day then return cache end
        cache = { day = day }
        local learning = {}
        if cards() then
            for _, c in ipairs(cards():cards()) do
                if (c.reviews or 0) > 0 and c.source and c.source.ref then learning[#learning + 1] = c.source.ref end
            end
        end
        local ref = Today.verse_ref(texts, f.now, learning, f.past and f.past.r.ref)
        if type(ref) == "string" then ref = Bible.parse_ref(ref) end
        local bibles = plugin:availableBibles()
        if not ref or #bibles == 0 then return cache end
        local bible = bibles[math.floor(f.now / 86400) % #bibles + 1]
        local passage = plugin:readPassage(bible, ref)
        local words = {}
        for _, v in ipairs(passage and passage.verses or {}) do words[#words + 1] = v.text end
        cache.ref, cache.bible = ref, bible
        cache.text = Bible.label(ref, bible.lang) .. " · " .. (#words > 0 and table.concat(words, " ") or "")
        return cache
    end

    local function tappable(widget, w, h, callback)
        local t = InputContainer:new{ dimen = Geom:new{ w = w, h = h }, widget }
        t.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return t.dimen end } } }
        function t:onTap() callback(); return true end
        return t
    end

    -- the texts, read again only when the user's file changes
    local texts_cache, texts_mtime
    local function texts_now()
        local mtime = lfs.attributes(user_texts, "modification") or 0
        if mtime ~= texts_mtime then texts_cache, texts_mtime = Today.texts(user_texts), mtime end
        return texts_cache
    end

    function M.build(w)
        local texts = texts_now()
        local f = facts(texts)
        reward(f)
        local lines = Today.lines(texts, f)
        local tier = "neutral"
        if Mood then pcall(function() tier = TIER_MOOD[Mood.tier(Mood.read().score)] or "neutral" end) end

        -- suey and the bubble; a tap shows the next line
        local index = 1
        local stage = InputContainer:new{ dimen = Geom:new{ w = w, h = ROW_H } }
        local function fillStage()
            local line = lines[(index - 1) % math.max(1, #lines) + 1] or { text = "" }
            local sprite = critterImage(texts, line.mood or tier)
            local sw = sprite and sprite:getSize().w + GAP or 0
            local bubble
            if Bubble then
                local ok, b = pcall(Bubble.build, {
                    w = w - sw, h = ROW_H, side = sprite and "left" or nil, message = line.text,
                    msg_face = Font:getFace("cfont", 18), msg_bold = true,
                    det_face = Font:getFace("cfont", 14), det_bold = false,
                    scale = 1, style = "smooth", unit = Screen:scaleBySize(2),
                })
                if ok then bubble = b end
            end
            bubble = bubble or FrameContainer:new{
                width = w - sw, height = ROW_H, radius = Screen:scaleBySize(10), bordersize = Screen:scaleBySize(2),
                TextBoxWidget:new{ text = line.text, width = w - sw - Screen:scaleBySize(24), face = Font:getFace("cfont", 18), bold = true },
            }
            stage[1] = HorizontalGroup:new{ align = "center", sprite or HorizontalSpan:new{ width = 0 }, HorizontalSpan:new{ width = sprite and GAP or 0 }, bubble }
        end
        fillStage()
        stage.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return stage.dimen end } } }
        function stage:onTap()
            index = index + 1
            fillStage()
            UIManager:setDirty("all", function() return "ui", stage.dimen end)
            return true
        end

        -- the verse of the day
        local v = verseOfDay(texts, f)
        local verse = TextBoxWidget:new{
            text = v.text or "", width = w, height = math.floor(verse_h), height_overflow_show_ellipsis = true,
            face = Font:getFace("cfont", VERSE_FONT),
        }
        verse = tappable(verse, w, math.floor(verse_h), function() if v.ref then plugin:preview(v.ref, v.bible) end end)

        -- the buttons
        local buttons = {}
        if cards() and (f.due or 0) > 0 then
            buttons[#buttons + 1] = { Today.fill(texts.review or "Review {due}", f) or "Review", function() ui().flashcards:review() end }
        end
        buttons[#buttons + 1] = { texts.reflect or "Reflect", function() plugin:browseReflections() end }
        if songs() then
            buttons[#buttons + 1] = { texts.sing or "Sing", function()
                local cs = songs()
                local ids = cs:favouriteIds()
                if #ids > 0 then cs:showSong(ids[math.floor(os.time() / 86400) % #ids + 1]) else cs:showSearch() end
            end }
        end
        local row = HorizontalGroup:new{}
        local bw = math.floor((w - GAP * (#buttons - 1)) / #buttons)
        for i, b in ipairs(buttons) do
            if i > 1 then table.insert(row, HorizontalSpan:new{ width = GAP }) end
            table.insert(row, Button:new{ text = b[1], callback = b[2], width = bw, height = BTN_H,
                bordersize = Screen:scaleBySize(1), radius = Screen:scaleBySize(8), text_font_size = 16 })
        end

        return VerticalGroup:new{ align = "left", stage, VerticalSpan:new{ width = GAP }, verse, VerticalSpan:new{ width = GAP }, row }
    end

    return M
end

-- registers the section with SimpleUI, when it is installed
function Today.register(plugin)
    local ok, Registry = pcall(require, "modules/moduleregistry")
    if not (ok and Registry and Registry.register) then return false end
    Registry.register(Today.module(plugin))
    return true
end

return Today
