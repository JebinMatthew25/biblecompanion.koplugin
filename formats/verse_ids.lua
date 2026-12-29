--[[ Verse ids: every verse carries an id "v" + book number (2 digits) + chapter
     (3) + verse (3), e.g. <a id="v43003016"/><sup>16</sup> for John 3:16, and the
     verse number follows as <sup>16</sup>. Used by Thomas Nelson editions such as
     the NKJV Study Bible. Exact: book and chapter come from the id itself. ]]
local Books = require("biblecompanion_books")

return {
    name = "Verse ids (v43003016)",
    -- not verse text: section headings, parallel passages, chapter numbers, note marks
    skip = {
        '<p class="ah"[^>]*>.-</p>', '<p class="bh"[^>]*>.-</p>', '<p class="cn"[^>]*>.-</p>',
        "<sup>.-</sup>",
    },
    stops = { '<div class="chap"', "<h1", "<h2" },
    -- finding a verse: the id it carries
    anchor = function(ref)
        return string.format("v%02d%03d%03d", Books.get(ref.book).number, ref.chapter, ref.from)
    end,
    marks = function(html)
        local marks = {}
        -- KOReader may prefix ids ("_doc_fragment_59_ v43003016")
        for at, b, c, v in html:gmatch('()id="[^"]-v(%d%d)(%d%d%d)(%d%d%d)"') do
            -- the marker runs from its tag to the end of the verse number (<sup>16</sup>)
            local s = html:sub(1, at):match(".*()<") or at
            local _, e = html:find("</sup>", at, true)
            if e then
                local close = html:match("^</[as][pan]*>", e + 1)
                e = e + 1 + (close and #close or 0)
                marks[#marks + 1] = { s = s, e = e, book = Books.by_number(b),
                                      chapter = tonumber(c), verse = tonumber(v) }
            end
        end
        return marks
    end,
}
