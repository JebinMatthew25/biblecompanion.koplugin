--[[--
The 66 books: a code shared by every Bible (USFM: GEN … REV), English names and
abbreviations, and the Tamil names of the Bible Society of India. Formats use
M.find(name) to turn whatever a Bible calls a book into its code.

    M.find("யோவான்")                                  -> "JHN"
    M.find("The First Epistle General of John")       -> "1JN"
    M.find("The Revelation of Saint John the Divine") -> "REV"
    M.by_number(43)                                   -> "JHN"
--]]--

local M = {}

-- code, English name, other English names/abbreviations, Tamil (BSI)
local BOOKS = {
    { "GEN", "Genesis", { "Gen", "Ge", "Gn" }, "ஆதியாகமம்" },
    { "EXO", "Exodus", { "Ex", "Exod" }, "யாத்திராகமம்" },
    { "LEV", "Leviticus", { "Lev", "Lv" }, "லேவியராகமம்" },
    { "NUM", "Numbers", { "Num", "Nu", "Nm" }, "எண்ணாகமம்" },
    { "DEU", "Deuteronomy", { "Deut", "Dt" }, "உபாகமம்" },
    { "JOS", "Joshua", { "Josh", "Jos" }, "யோசுவா" },
    { "JDG", "Judges", { "Judg", "Jdg" }, "நியாயாதிபதிகள்" },
    { "RUT", "Ruth", { "Ru" }, "ரூத்" },
    { "1SA", "1 Samuel", { "1 Sam", "1 Sa" }, "1 சாமுவேல்" },
    { "2SA", "2 Samuel", { "2 Sam", "2 Sa" }, "2 சாமுவேல்" },
    { "1KI", "1 Kings", { "1 Kgs", "1 Kin", "1 Ki" }, "1 இராஜாக்கள்" },
    { "2KI", "2 Kings", { "2 Kgs", "2 Kin", "2 Ki" }, "2 இராஜாக்கள்" },
    { "1CH", "1 Chronicles", { "1 Chr", "1 Chron" }, "1 நாளாகமம்" },
    { "2CH", "2 Chronicles", { "2 Chr", "2 Chron" }, "2 நாளாகமம்" },
    { "EZR", "Ezra", { "Ezr" }, "எஸ்றா" },
    { "NEH", "Nehemiah", { "Neh" }, "நெகேமியா" },
    { "EST", "Esther", { "Esth", "Est" }, "எஸ்தர்" },
    { "JOB", "Job", { "Jb" }, "யோபு" },
    { "PSA", "Psalms", { "Psalm", "Ps", "Psa" }, "சங்கீதம்" },
    { "PRO", "Proverbs", { "Prov", "Pr" }, "நீதிமொழிகள்" },
    { "ECC", "Ecclesiastes", { "Eccl", "Ecc", "Qoheleth" }, "பிரசங்கி" },
    { "SNG", "Song of Solomon", { "Song of Songs", "Song", "Canticles" }, "உன்னதப்பாட்டு" },
    { "ISA", "Isaiah", { "Isa", "Is" }, "ஏசாயா" },
    { "JER", "Jeremiah", { "Jer" }, "எரேமியா" },
    { "LAM", "Lamentations", { "Lam" }, "புலம்பல்" },
    { "EZK", "Ezekiel", { "Ezek", "Eze" }, "எசேக்கியேல்" },
    { "DAN", "Daniel", { "Dan", "Dn" }, "தானியேல்" },
    { "HOS", "Hosea", { "Hos" }, "ஓசியா" },
    { "JOL", "Joel", { "Jl" }, "யோவேல்" },
    { "AMO", "Amos", { "Am" }, "ஆமோஸ்" },
    { "OBA", "Obadiah", { "Obad", "Ob" }, "ஒபதியா" },
    { "JON", "Jonah", { "Jon" }, "யோனா" },
    { "MIC", "Micah", { "Mic" }, "மீகா" },
    { "NAM", "Nahum", { "Nah" }, "நாகூம்" },
    { "HAB", "Habakkuk", { "Hab" }, "ஆபகூக்" },
    { "ZEP", "Zephaniah", { "Zeph", "Zep" }, "செப்பனியா" },
    { "HAG", "Haggai", { "Hag" }, "ஆகாய்" },
    { "ZEC", "Zechariah", { "Zech", "Zec" }, "சகரியா" },
    { "MAL", "Malachi", { "Mal" }, "மல்கியா" },
    { "MAT", "Matthew", { "Matt", "Mt" }, "மத்தேயு" },
    { "MRK", "Mark", { "Mk", "Mar" }, "மாற்கு" },
    { "LUK", "Luke", { "Lk", "Luk" }, "லூக்கா" },
    { "JHN", "John", { "Jn", "Joh" }, "யோவான்" },
    { "ACT", "Acts", { "Acts of the Apostles", "Ac" }, "அப்போஸ்தலர்" },
    { "ROM", "Romans", { "Rom", "Ro" }, "ரோமர்" },
    { "1CO", "1 Corinthians", { "1 Cor", "1 Co" }, "1 கொரிந்தியர்" },
    { "2CO", "2 Corinthians", { "2 Cor", "2 Co" }, "2 கொரிந்தியர்" },
    { "GAL", "Galatians", { "Gal" }, "கலாத்தியர்" },
    { "EPH", "Ephesians", { "Eph" }, "எபேசியர்" },
    { "PHP", "Philippians", { "Phil", "Php" }, "பிலிப்பியர்" },
    { "COL", "Colossians", { "Col" }, "கொலோசெயர்" },
    { "1TH", "1 Thessalonians", { "1 Thess", "1 Th" }, "1 தெசலோனிக்கேயர்" },
    { "2TH", "2 Thessalonians", { "2 Thess", "2 Th" }, "2 தெசலோனிக்கேயர்" },
    { "1TI", "1 Timothy", { "1 Tim", "1 Ti" }, "1 தீமோத்தேயு" },
    { "2TI", "2 Timothy", { "2 Tim", "2 Ti" }, "2 தீமோத்தேயு" },
    { "TIT", "Titus", { "Tit" }, "தீத்து" },
    { "PHM", "Philemon", { "Philem", "Phm" }, "பிலேமோன்" },
    { "HEB", "Hebrews", { "Heb" }, "எபிரெயர்" },
    { "JAS", "James", { "Jas", "Jm" }, "யாக்கோபு" },
    { "1PE", "1 Peter", { "1 Pet", "1 Pe" }, "1 பேதுரு" },
    { "2PE", "2 Peter", { "2 Pet", "2 Pe" }, "2 பேதுரு" },
    { "1JN", "1 John", { "1 Jn", "1 Jo" }, "1 யோவான்" },
    { "2JN", "2 John", { "2 Jn", "2 Jo" }, "2 யோவான்" },
    { "3JN", "3 John", { "3 Jn", "3 Jo" }, "3 யோவான்" },
    { "JUD", "Jude", { "Jud" }, "யூதா" },
    { "REV", "Revelation", { "Rev", "Re", "Apocalypse" }, "வெளிப்படுத்தின விசேஷம்" },
}

M.codes = {}
local by_code, exact, bases = {}, {}, {}

-- lower case, ordinals as digits, no punctuation, single spaces
local ORDINALS = { first = "1", second = "2", third = "3", i = "1", ii = "2", iii = "3",
                   ["1st"] = "1", ["2nd"] = "2", ["3rd"] = "3" }
local function norm(s)
    s = (s or ""):lower():gsub("[%.,:;'’]", " "):gsub("%s+", " ")
    local words = {}
    for w in s:gmatch("%S+") do words[#words + 1] = ORDINALS[w] or w end
    return table.concat(words, " ")
end
M.norm = norm

for i, b in ipairs(BOOKS) do
    local code = b[1]
    M.codes[i] = code
    by_code[code] = { code = code, number = i, en = b[2], ta = b[4] }
    for _, n in ipairs({ b[2], b[4], code }) do exact[norm(n)] = exact[norm(n)] or code end
    for _, n in ipairs(b[3]) do exact[norm(n)] = exact[norm(n)] or code end
    -- base name for titles like "The First Epistle General of John": name without its number
    local num, base = b[2]:match("^(%d) (.+)$")
    base = (base or b[2]):lower()
    bases[base] = bases[base] or {}
    bases[base][num or ""] = code
end
-- longer names first, so the fuller name wins where two match at the same place
local base_list = {}
for base in pairs(bases) do base_list[#base_list + 1] = base end
table.sort(base_list, function(a, b) return #a > #b end)

function M.get(code) return by_code[code] end
function M.by_number(n) return M.codes[tonumber(n)] end

-- A book's name in a language ("ta" or "en"), for labels.
function M.name(code, lang)
    local b = by_code[code]
    if not b then return code end
    return (lang == "ta" and b.ta) or b.en
end

--[[ The code for a book name, an abbreviation, or a long title such as
     "The Second Book of Moses: Called Exodus". nil if unknown. --]]
-- a book by its exact name or abbreviation only ("1 Cor", "Ps", "யோவான்")
function M.exact(name) return exact[norm(name)] end

function M.find(name)
    local n = norm(name)
    if n == "" then return nil end
    if exact[n] then return exact[n] end
    -- a long title: the earliest book name in it, with its number if the title has one
    local padded = " " .. n .. " "
    local best, best_pos
    for _, base in ipairs(base_list) do
        local pos = padded:find(" " .. base .. " ", 1, true)
        if pos and (not best_pos or pos < best_pos) then best, best_pos = base, pos end
    end
    if not best then return nil end
    local ordinal = n:match("^(%d) ") or n:match(" (%d) ")
    local codes = bases[best]
    if ordinal and codes[ordinal] then return codes[ordinal] end
    return codes[""]
end

return M
