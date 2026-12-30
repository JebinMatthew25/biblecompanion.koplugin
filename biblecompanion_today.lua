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

-- the moments that are true now, the most special first
function Today.moments(texts, facts)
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
    return moments
end

function Today.vars(facts)
    return {
        due = facts.due, streak = facts.streak, days = facts.days_away, song = facts.song,
        ref = (facts.past or facts.newest or {}).ref,
        when = facts.newest and (facts.newest.days == 0 and "today" or "yesterday"),
    }
end

--[[ suey's lines for now, in order (the first is shown; a tap shows the next).
     facts: now, due, streak, reviewed (today), days_away, newest = { ref, days },
     past = { ref }, song. Returns { { text, mood, key }, … }; key: the moment. ]]
-- rand (optional): on about half the days one line is a quiz teaser (texts.quiz), second,
-- whose tap starts a game
function Today.lines(texts, facts, rand)
    local vars = Today.vars(facts)
    local out = {}
    for _, key in ipairs(Today.moments(texts, facts)) do
        local list = texts[key]
        if type(list) == "string" then list = { list } end
        for _, line in ipairs(type(list) == "table" and list or {}) do
            local text = Today.fill(type(line) == "table" and line[1] or line, key == "reflected" and
                { ref = facts.newest.ref, when = vars.when } or vars)
            if text then out[#out + 1] = { text = text, mood = type(line) == "table" and line.mood or nil, key = key } end
        end
    end
    if rand and texts.quiz and #texts.quiz > 0 and rand() < 0.5 then
        local q = texts.quiz[rand(#texts.quiz)]
        table.insert(out, math.min(2, #out + 1), { text = type(q) == "table" and q[1] or q,
            mood = type(q) == "table" and q.mood or "playful", key = "quiz" })
    end
    return out
end

-- a talk exchange for the moment (one of those for a moment that is true, else any)
function Today.exchange(texts, facts, rand)
    local now = {}
    for _, key in ipairs(Today.moments(texts, facts)) do now[key] = true end
    if now.due_one then now.due = true end
    local fitting, any = {}, {}
    for _, ex in ipairs(texts.talk or {}) do
        if ex.when == "any" or not ex.when then any[#any + 1] = ex
        elseif now[ex.when] then fitting[#fitting + 1] = ex end
    end
    -- a moment's own exchange about half of the time
    local pool = (#fitting > 0 and (#any == 0 or rand(2) == 1)) and fitting or any
    return pool[rand(#pool)]
end

function Today.shuffle(list, rand)
    for i = #list, 2, -1 do
        local j = rand(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

--[[ Game rounds: { question, answers = { … } (shuffled), right = the right answer },
     plus what the screen needs. rand(n): 1..n ]]
-- Who said it?
function Today.who_said(texts, rand)
    local list = texts.who_said or {}
    if #list == 0 then return nil end
    local item = list[rand(#list)]
    return { question = Today.fill(texts.game.who_said, { quote = item[1] }), right = item[2],
        answers = Today.shuffle({ item[2], item[3], item[4] }, rand) }
end

-- Which book? (the verse's words are read by the caller: round.ref) book_name(code)
function Today.which_book(texts, rand, books, book_name)
    local list = texts.which_book or {}
    if #list == 0 then return nil end
    local ref = require("biblecompanion_bible").parse_ref(list[rand(#list)])
    if not ref then return nil end
    -- the wrong answers from the same part of the Bible (Law, History, Poetry, Prophets,
    -- Gospels, Letters …), else its nearest books: not an easy guess
    local number
    for n, code in ipairs(books) do if code == ref.book then number = n end end
    if not number then return nil end
    local PARTS = { 5, 17, 22, 27, 39, 43, 44, 58, 65, 66 } -- the last book of each part
    local first, last = 1, #books
    for _, edge in ipairs(PARTS) do
        if number <= edge then last = edge; break end
        first = edge + 1
    end
    local pool = {}
    for n = first, last do if n ~= number then pool[#pool + 1] = n end end
    for d = 1, #books do -- a short part: its neighbours too
        if #pool >= 2 then break end
        for _, n in ipairs({ number - d, number + d }) do
            if books[n] and (n < first or n > last) then pool[#pool + 1] = n end
        end
    end
    Today.shuffle(pool, rand)
    local names = { book_name(ref.book) }
    for i = 1, 2 do names[#names + 1] = book_name(books[pool[i]]) end
    return { question = texts.game.which_book, ref = ref, right = names[1], answers = Today.shuffle(names, rand) }
end

-- Finish the verse: verses = { "the whole text", … } (one is enough, of 6 words or more).
-- The wrong endings are the same ending with one word changed: for a close one
-- (texts.finish_swaps: called/chosen, love/fear …), else for a word of another verse,
-- so every choice reads well and only the exact words tell. Else, other verses' endings.
function Today.finish(texts, rand, verses)
    local usable = {}
    for _, v in ipairs(verses) do
        local words = {}
        for w in v:gmatch("%S+") do words[#words + 1] = w end
        if #words >= 6 then usable[#usable + 1] = words end
    end
    if #usable == 0 then return nil end
    Today.shuffle(usable, rand)
    local function tail_of(words)
        local from = math.ceil(#words / 2) + 1
        local tail = {}
        for k = from, math.min(#words, from + 6) do tail[#tail + 1] = words[k] end
        return tail, (#words > from + 6 and " …" or "")
    end
    local first = usable[1]
    local start = table.concat(first, " ", 1, math.ceil(#first / 2))
    local tail, more = tail_of(first)
    local function text(t) return table.concat(t, " ") .. more end
    local right = text(tail)
    -- "called," -> "", "called", ","
    local function split(w) return w:match("^([^%w\128-\255]*)(.-)([^%w\128-\255]*)$") end
    local function like(model, word) -- the case of the word it stands for
        if model:match("^%u%u") then return word:upper() end
        if model:match("^%u") then return (word:gsub("^%l", string.upper)) end
        return word:lower()
    end
    local swaps = {}
    for _, set in ipairs(texts.finish_swaps or {}) do
        for a, w in ipairs(set) do
            local key = w:lower()
            swaps[key] = swaps[key] or {}
            for b, x in ipairs(set) do if a ~= b then table.insert(swaps[key], x) end end
        end
    end
    local wrong, seen = {}, { [right] = true }
    local function try(k, word)
        local pre, core, post = split(tail[k])
        local t = { unpack(tail) }
        t[k] = pre .. like(core, word) .. post
        local s = text(t)
        if #wrong < 2 and not seen[s] then seen[s] = true; wrong[#wrong + 1] = s end
    end
    -- 1. a word for a close one
    local spots = {}
    for k, w in ipairs(tail) do
        local _, core = split(w)
        if swaps[core:lower()] then spots[#spots + 1] = k end
    end
    Today.shuffle(spots, rand)
    for _, k in ipairs(spots) do
        local _, core = split(tail[k])
        local options = swaps[core:lower()]
        try(k, options[rand(#options)])
    end
    -- 2. a word of another verse in place of a long one (not a small word: it would not read)
    if #wrong < 2 then
        local pool, long = {}, {}
        for i = 2, #usable do
            for _, w in ipairs(usable[i]) do
                local _, core = split(w)
                if #core >= 5 then pool[#pool + 1] = core end
            end
        end
        for k, w in ipairs(tail) do
            local _, core = split(w)
            if #core >= 5 then long[#long + 1] = k end
        end
        for _try = 1, 12 do
            if #wrong >= 2 or #pool == 0 or #long == 0 then break end
            local k = long[rand(#long)]
            local _, core = split(tail[k])
            local x = pool[rand(#pool)]
            local same_script = (x:find("[\128-\255]") ~= nil) == (core:find("[\128-\255]") ~= nil)
            if same_script and x:lower() ~= core:lower() then try(k, x) end
        end
    end
    -- 3. other verses' endings
    for i = 2, #usable do
        if #wrong >= 2 then break end
        local t, m = tail_of(usable[i])
        local s = table.concat(t, " ") .. m
        if not seen[s] then seen[s] = true; wrong[#wrong + 1] = s end
    end
    if #wrong < 2 then return nil end
    return { question = Today.fill(texts.game.finish, { start = start }), right = right,
        answers = Today.shuffle({ right, wrong[1], wrong[2] }, rand) }
end

--[[ The verse of the day: a reflection of this day in an earlier year, else on some
     days a verse being learned, else one of texts.verses; the same all day.
     Returns a reference text ("Psalm 23:1") or a ref table. ]]
function Today.verse_ref(texts, now, learning, past, hourly)
    if past then return past end
    -- whole days, or hours (any fixed offset will do)
    local day = math.floor((now + 19800) / (hourly and 3600 or 86400))
    if learning and #learning > 0 and day % 3 == 0 then return learning[day % #learning + 1] end
    local list = texts.verses or {}
    if #list == 0 then return nil end
    return list[(day * 7919) % #list + 1]
end

-- ---------------------------------------------------------------- the section

-- tier of SimpleUI's mood score → suey's picture
local TIER_MOOD = { grumpy = "sad", meh = "neutral", okay = "neutral", happy = "happy", radiant = "love" }

-- "The King James Version of the Bible" → "KJV"; a title without such words stays
function Today.short_title(title)
    local t = (title or ""):gsub("%b()", ""):gsub("^%s*[Tt]he%s+", ""):gsub("%s+of the Bible%s*$", ""):gsub("%s+$", "")
    local initials = {}
    for word in t:gmatch("%S+") do
        if word:match("^%u") then initials[#initials + 1] = word:sub(1, 1) end
    end
    return #initials >= 2 and table.concat(initials) or t
end

function Today.module(plugin)
    local Blitbuffer = require("ffi/blitbuffer")
    local ButtonDialog = require("ui/widget/buttondialog")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local DataStorage = require("datastorage")
    local Font = require("ui/font")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local Geom = require("ui/geometry")
    local GestureRange = require("ui/gesturerange")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local InputContainer = require("ui/widget/container/inputcontainer")
    local TextBoxWidget = require("ui/widget/textboxwidget")
    local TextWidget = require("ui/widget/textwidget")
    local UIManager = require("ui/uimanager")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local lfs = require("libs/libkoreader-lfs")
    local Screen = require("device").screen
    local Bible = require("biblecompanion_bible")
    local Books = require("biblecompanion_books")
    local _ = require("gettext")

    -- SimpleUI's critter parts, when they are there
    local function try(name) local ok, m = pcall(require, name); return ok and m or nil end
    local Sprite, Bubble, Mood = try("modules/critter/sui_sprite"), try("modules/critter/sui_bubble"), try("modules/critter/sui_mood")
    local TalkWindow, Paths = try("modules/critter/sui_talk_window"), try("infra/sui_paths")

    local M = {
        id = "biblecompanion_today", name = _("Today (Bible Companion)"), category = "extras",
        enabled_key = "biblecompanion_today_enabled", default_on = true,
    }
    local user_texts = DataStorage:getSettingsDir() .. "/biblecompanion/today.lua"
    local ROW_H, GAP = Screen:scaleBySize(96), Screen:scaleBySize(8)
    local MSG_FACE, ANSWER_FACE = Font:getFace("cfont", 18), Font:getFace("cfont", 16)
    local VERSE_FACE, SOURCE_FACE = Font:getFace("cfont", 18), Font:getFace("cfont", 14)
    local VERSE_H = math.floor(3 * VERSE_FACE.size * 1.45)
    local SOURCE_H = math.floor(SOURCE_FACE.size * 1.6)

    function M.getHeight() return ROW_H + 2 * GAP + VERSE_H + SOURCE_H end

    local function ui() return plugin.ui end
    local function cards() local f = ui().simpleflashcards; return f and f:getStore() end
    local function songs() return ui().christiansongs end
    local function pick(list) return list[math.random(#list)] end

    -- the texts, read again only when the user's file changes
    local texts_cache, texts_mtime
    local function texts()
        local mtime = lfs.attributes(user_texts, "modification") or 0
        if mtime ~= texts_mtime then texts_cache, texts_mtime = Today.texts(user_texts), mtime end
        return texts_cache
    end

    -- what is true today
    local function facts()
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
            f.newest = { ref = Bible.label(newest.ref, "en"), days = math.floor((now - (newest.updated or 0)) / 86400), r = newest }
        end
        if past then f.past = { ref = Bible.label(past.ref, "en"), r = past } end
        return f
    end

    local function mood(delta, reward)
        if not (Mood and delta and delta ~= 0) then return end
        pcall(function() Mood.write(reward and Mood.reward(Mood.read(), delta) or Mood.applyChoice(Mood.read(), delta)) end)
    end

    -- suey rejoices with you: SimpleUI's mood rises once a day for study and for writing
    local function reward(f)
        local day = os.date("%Y-%m-%d")
        local done = G_reader_settings:readSetting("biblecompanion_today_reward") or {}
        if done.day ~= day then done = { day = day } end
        if f.reviewed and not done.reviewed then done.reviewed = true; mood(6, true) end
        if f.newest and f.newest.days == 0 and not done.reflected then done.reflected = true; mood(4, true) end
        G_reader_settings:saveSetting("biblecompanion_today_reward", done)
    end

    -- the poses with nothing drawn at the top right corner of the picture
    local PLAIN_POSES = { neutral = true, happy = true, sad = true, shy = true }

    local function critterImage(name, which)
        if not (Sprite and Paths) then return nil end
        for _, dir in ipairs({ DataStorage:getSettingsDir() .. "/simpleui/sui_critters/" .. name,
                Paths.getPluginDir() .. "modules/critter/assets/" .. name }) do
            for _, m in ipairs({ which, "neutral" }) do
                local path = dir .. "/" .. m .. ".png"
                if lfs.attributes(path, "mode") == "file" then
                    local ok, s = pcall(Sprite.new, Sprite, { path = path, max_w = ROW_H, max_h = ROW_H, shadow = true })
                    if ok then return s, m end
                end
            end
        end
    end

    local function tappable(widget, callback)
        local size = widget:getSize()
        local t = InputContainer:new{ dimen = Geom:new{ w = size.w, h = size.h }, widget }
        t.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return t.dimen end } } }
        function t:onTap() callback(); return true end
        return t
    end

    -- the verse of the day, read from one of your Bibles (the same all day)
    local verse_cache = {}
    local function verseOfDay(f)
        local hourly = G_reader_settings:isTrue("biblecompanion_verse_hourly")
        local day = os.date(hourly and "%Y-%m-%d %H" or "%Y-%m-%d")
        if verse_cache.day == day then return verse_cache end
        verse_cache = { day = day }
        local learning = {}
        if cards() then
            for _, c in ipairs(cards():cards()) do
                if (c.reviews or 0) > 0 and c.source and c.source.ref then learning[#learning + 1] = c.source.ref end
            end
        end
        local ref = Today.verse_ref(texts(), f.now, learning, f.past and f.past.r.ref, hourly)
        if type(ref) == "string" then ref = Bible.parse_ref(ref) end
        local bibles = plugin:availableBibles()
        if not ref or #bibles == 0 then return verse_cache end
        local bible = bibles[math.floor(f.now / (hourly and 3600 or 86400)) % #bibles + 1]
        local passage = plugin:readPassage(bible, ref)
        local words = {}
        for _, v in ipairs(passage and passage.verses or {}) do words[#words + 1] = v.text end
        verse_cache.ref, verse_cache.bible = ref, bible
        verse_cache.text = table.concat(words, " ")
        verse_cache.source = "— " .. Bible.label(ref, bible.lang) .. " · " .. Today.short_title(bible.title)
        return verse_cache
    end

    -- ---------------------------------------------------------------- suey

    local state = { index = 1, reply = nil } -- the line shown; reply: suey's answer in the talk

    -- suey and the bubble, w wide: tap the bubble for its action (or the next line),
    -- tap suey to talk
    local function stage(w)
        local root = InputContainer:new{ dimen = Geom:new{ w = w, h = ROW_H } }
        local f, lines, critter, critter_plain, bubble_box
        local function repaint() UIManager:setDirty("all", function() return "ui", root.dimen end) end
        local fill

        -- the conversation window, by SimpleUI's critter (or a plain dialog without it)
        local function window(o)
            local bubble_rect = bubble_box and bubble_box.dimen
            if TalkWindow and bubble_rect and bubble_rect.x then
                local ok = pcall(TalkWindow.open, {
                    opener = o.opener, opener_lines = 5, options = o.options, other = o.other,
                    anchor = Geom:new{ x = bubble_rect.x, y = bubble_rect.y, w = bubble_rect.w, h = bubble_rect.h },
                    side = "left", critter_rect = critter_plain and critter.dimen and Geom:new(critter.dimen) or nil,
                    style = "smooth", unit = Screen:scaleBySize(2), scale = 1,
                    faces = { message = MSG_FACE, message_bold = true, answer = ANSWER_FACE },
                })
                if ok then return end
            end
            local dialog
            local rows = {}
            for _, opt in ipairs(o.options) do
                rows[#rows + 1] = { { text = opt.text, callback = function() UIManager:close(dialog); opt.on_pick() end } }
            end
            if o.other then rows[#rows + 1] = { { text = o.other.text, callback = function() UIManager:close(dialog); o.other.on_pick() end } } end
            dialog = ButtonDialog:new{ title = o.opener, buttons = rows }
            UIManager:show(dialog)
        end

        local function say(line) state.reply = line; fill(); repaint() end
        local function nextLine() state.reply = nil; state.index = state.index + 1; fill(); repaint() end

        local function sing()
            local cs = songs()
            if not cs then return end
            local ids = cs:favouriteIds()
            if #ids > 0 then cs:showSong(ids[math.floor(os.time() / 86400) % #ids + 1]) else cs:showSearch() end
        end

        local game -- (forward)
        local function result(ok, answer)
            local g = texts().game
            local line = pick(ok and g.right or g.wrong)
            if ok then mood(2) end
            window{
                opener = Today.fill(type(line) == "table" and line[1] or line, { answer = answer }),
                options = {
                    { text = g.again, on_pick = function() game() end },
                    { text = g.enough, on_pick = function()
                        local d = pick(g.done)
                        say({ text = type(d) == "table" and d[1] or d, mood = type(d) == "table" and d.mood or "love" })
                    end },
                },
            }
        end
        game = function()
            local t = texts()
            local kinds = { "who_said", "which_book" }
            local verses = {}
            if cards() then
                for _, c in ipairs(cards():cards()) do if c.back and (c.reviews or 0) > 0 then verses[#verses + 1] = c.back end end
            end
            if #verses >= 1 then kinds[#kinds + 1] = "finish" end
            local kind = pick(kinds)
            local round, opener
            if kind == "which_book" then
                local bibles = plugin:availableBibles()
                local bible = #bibles > 0 and pick(bibles)
                local codes = {}
                for n = 1, 66 do codes[n] = Books.by_number(n) end
                round = bible and Today.which_book(t, math.random, codes, function(c) return Books.name(c, bible.lang) end)
                local passage = round and plugin:readPassage(bible, round.ref)
                if passage and passage.verses[1] then
                    opener = round.question .. "\n“" .. passage.verses[1].text .. "”"
                else
                    round = nil
                end
            elseif kind == "finish" then
                round = Today.finish(t, math.random, verses)
            end
            if not round then round = Today.who_said(t, math.random) end
            if not round then return end
            local options = {}
            for _, a in ipairs(round.answers) do
                options[#options + 1] = { text = a, on_pick = function() result(a == round.right, round.right) end }
            end
            window{ opener = opener or round.question, options = options }
        end

        local function question()
            local v = verseOfDay(f)
            if v.ref then plugin:editReflection(nil, v.ref, nil, nil, pick(texts().questions)) end
        end

        -- the line's action: review, the reflection it speaks of, sing; else the next line
        local function act(line)
            local action = line.key and texts().actions and texts().actions[line.key]
            if action == "review" and ui().simpleflashcards then return ui().simpleflashcards:review() end
            if action == "reflection" then
                local r = (line.key == "on_this_day" and f.past or f.newest)
                if r and r.r then return plugin:reflectionNote(r.r) end
            end
            if action == "sing" and songs() then return sing() end
            if line.key == "quiz" then return game() end
            nextLine()
        end

        local function more()
            local a = texts().answers
            local options = {}
            if cards() then options[#options + 1] = { text = a.review, on_pick = function() ui().simpleflashcards:review() end } end
            if songs() then options[#options + 1] = { text = a.sing, on_pick = sing } end
            options[#options + 1] = { text = a.reflect, on_pick = function() plugin:browseReflections() end }
            options[#options + 1] = { text = a.game, on_pick = function() game() end }
            options[#options + 1] = { text = a.question, on_pick = question }
            window{ options = options, other = { text = a.another, on_pick = nextLine } }
        end

        local function talk()
            local t = texts()
            local ex = Today.exchange(t, f, math.random)
            if not ex then return more() end
            local vars = Today.vars(f)
            local options = {}
            for _, o in ipairs(ex.options or {}) do
                options[#options + 1] = { text = o[1], on_pick = function()
                    mood(o.delta)
                    local r = o.reply or {}
                    say({ text = Today.fill(r[1] or "", vars) or r[1], mood = r.mood })
                end }
            end
            window{ opener = Today.fill(pick(ex.opener), vars) or ex.opener[1], options = options,
                other = { text = t.answers.more, on_pick = more } }
        end

        fill = function()
            local t = texts()
            f = f or facts()
            lines = lines or Today.lines(t, f, math.random)
            local line = state.reply or lines[(state.index - 1) % math.max(1, #lines) + 1] or { text = "" }
            local tier = "neutral"
            if Mood then pcall(function() tier = TIER_MOOD[Mood.tier(Mood.read().score)] or "neutral" end) end
            local sprite, shown = critterImage(t.critter or "suey", line.mood or tier)
            critter = sprite and tappable(sprite, talk) or nil
            -- SimpleUI marks an open talk window with a "?" at the critter's top right
            -- corner: only where the picture has nothing there (no "!", heart, Zz…)
            critter_plain = PLAIN_POSES[shown] or false
            local sw = sprite and sprite:getSize().w + GAP or 0
            local bubble
            if Bubble then
                local ok, b = pcall(Bubble.build, {
                    w = w - sw, h = ROW_H, side = sprite and "left" or nil, message = line.text,
                    msg_face = MSG_FACE, msg_bold = true, det_face = SOURCE_FACE, det_bold = false,
                    scale = 1, style = "smooth", unit = Screen:scaleBySize(2),
                })
                if ok then bubble = b end
            end
            bubble = bubble or FrameContainer:new{
                width = w - sw, height = ROW_H, radius = Screen:scaleBySize(10), bordersize = Screen:scaleBySize(2),
                TextBoxWidget:new{ text = line.text, width = w - sw - Screen:scaleBySize(24), face = MSG_FACE, bold = true },
            }
            bubble_box = tappable(bubble, function() act(line) end)
            root[1] = HorizontalGroup:new{ align = "center", critter or HorizontalSpan:new{ width = 0 },
                HorizontalSpan:new{ width = sprite and GAP or 0 }, bubble_box }
        end
        fill()
        reward(f)
        return root
    end
    Today.stage = stage

    function M.build(w)
        local f = facts()
        local v = verseOfDay(f)
        -- the verse of the day, as a quote: centred, its source below
        -- no Bible known yet: say how the verse of the day comes
        local text = v.text and ("“" .. v.text .. "”") or _("Open one of your Bibles and read a page: the verse of the day shows here.")
        local box = TextBoxWidget:new{ text = text, width = w, face = VERSE_FACE, alignment = "center" }
        if box:getSize().h > VERSE_H then
            box:free()
            box = TextBoxWidget:new{ text = text, width = w, height = VERSE_H, height_overflow_show_ellipsis = true,
                face = VERSE_FACE, alignment = "center" }
        end
        -- the verse and its source together, in the middle of their space
        local verse = CenterContainer:new{ dimen = Geom:new{ w = w, h = VERSE_H + SOURCE_H },
            VerticalGroup:new{ align = "center", box,
                CenterContainer:new{ dimen = Geom:new{ w = w, h = SOURCE_H },
                    TextWidget:new{ text = v.source or "", face = SOURCE_FACE, bold = true, max_width = w } } } }
        return VerticalGroup:new{ align = "left",
            stage(w),
            VerticalSpan:new{ width = 2 * GAP },
            tappable(verse, function()
                if v.ref then plugin:noteToVerse("“" .. v.text .. "”", v.source, v.ref, v.bible) end
            end),
        }
    end

    return M
end

-- the swipe-down panel's critter row: suey and its lines instead, while it is on
function Today.patch_panel()
    local ok, Row = pcall(require, "modules/critter/sui_panel_row")
    if not (ok and type(Row) == "table" and Row.build) or Row._biblecompanion then return end
    local original = Row.build
    Row._biblecompanion = true
    Row.build = function(touch_menu, refs, width, ...)
        if Today.stage and G_reader_settings:nilOrTrue("biblecompanion_panel_suey") then
            local fine, w = pcall(Today.stage, width)
            if fine and w then return w end
        end
        return original(touch_menu, refs, width, ...)
    end
end

-- registers the section with SimpleUI, when it is installed
function Today.register(plugin)
    local ok, Registry = pcall(require, "modules/moduleregistry")
    if not (ok and Registry and Registry.register) then return false end
    Registry.register(Today.module(plugin))
    Today.patch_panel()
    return true
end

return Today
