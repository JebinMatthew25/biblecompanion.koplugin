--[[ eBible.org EPUBs (World English Bible, Berean Standard Bible, KJV, Tamil IRV and
     the other translations there): each verse starts with
     <span class="verse" id="JN3_16">16&#160;</span>, the id being eBible's book code,
     the chapter and the verse. Exact: the book and chapter come from the id. ]]
local Books = require("biblecompanion_books")

-- eBible's book codes (a numbered book's code ends with its number: R1 is 1 Chronicles)
local CODES = {
    GEN = "GN", EXO = "EX", LEV = "LV", NUM = "NU", DEU = "DT", JOS = "JS", JDG = "JG", RUT = "RT",
    ["1SA"] = "S1", ["2SA"] = "S2", ["1KI"] = "K1", ["2KI"] = "K2", ["1CH"] = "R1", ["2CH"] = "R2",
    EZR = "ER", NEH = "NH", EST = "ET", JOB = "JB", PSA = "PS", PRO = "PR", ECC = "EC", SNG = "SS",
    ISA = "IS", JER = "JR", LAM = "LM", EZK = "EK", DAN = "DN", HOS = "HS", JOL = "JL", AMO = "AM",
    OBA = "OB", JON = "JH", MIC = "MC", NAM = "NM", HAB = "HK", ZEP = "ZP", HAG = "HG", ZEC = "ZC",
    MAL = "ML", MAT = "MT", MRK = "MK", LUK = "LK", JHN = "JN", ACT = "AC", ROM = "RM",
    ["1CO"] = "C1", ["2CO"] = "C2", GAL = "GL", EPH = "EP", PHP = "PP", COL = "CL",
    ["1TH"] = "H1", ["2TH"] = "H2", ["1TI"] = "T1", ["2TI"] = "T2", TIT = "TT", PHM = "PM",
    HEB = "HB", JAS = "JM", ["1PE"] = "P1", ["2PE"] = "P2", ["1JN"] = "J1", ["2JN"] = "J2",
    ["3JN"] = "J3", JUD = "JD", REV = "RV",
}
local BOOK = {}
for book, code in pairs(CODES) do BOOK[code] = book end

-- "R129_30" -> "1CH", 29, 30 (a numbered book's code takes the first digit); verses
-- printed together ("RV12_17-18") count as the first
local function parse(id)
    local letters, digits, verse = id:match("^(%u+)(%d+)_(%d+)")
    if not letters then return nil end
    local book = BOOK[letters]
    if not book and #digits > 1 then
        book, digits = BOOK[letters .. digits:sub(1, 1)], digits:sub(2)
    end
    if book then return book, tonumber(digits), tonumber(verse) end
end

return {
    name = "eBible.org (verse ids like JN3_16)",
    -- not verse text: footnote marks and notes, chapter numbers, section headings,
    -- cross references, book divisions (Psalms: Book 1 …)
    skip = {
        "<a[^>]-noteref[^>]*>.-</a>", "<aside.-</aside>",
        "<div[^>]-class=.psalmlabel.[^>]*>.-</div>", "<div[^>]-class=.chapterlabel.[^>]*>.-</div>",
        "<div[^>]-class=.s%d?.[^>]*>.-</div>", "<div[^>]-class=.r.[^>]*>.-</div>",
        "<div[^>]-class=.ms%d?.[^>]*>.-</div>", "<div[^>]-class=.mt%d?.[^>]*>.-</div>",
    },
    stops = { "<DocFragment", "<ul class=", "class=\"main\"", "class='main'", "class=\"footnote\"", "class='footnote'" },
    -- finding a verse: the id it carries
    anchor = function(ref) return CODES[ref.book] and (CODES[ref.book] .. ref.chapter .. "_" .. ref.from) end,
    marks = function(html)
        local marks = {}
        -- KOReader may prefix ids ("_doc_fragment_5_ JN3_16") and change the quotes
        for s, id in html:gmatch("()<span[^>]-class=.verse.[^>]-id=.[^\"']-([%u%d]+_%d+).[^>]*>") do
            local book, chapter, verse = parse(id)
            local _, e = html:find("</span>", s, true)
            if book and e then
                marks[#marks + 1] = { s = s, e = e + 1, book = book, chapter = chapter, verse = verse }
            end
        end
        return marks
    end,
    _parse = parse, _codes = CODES,
}
