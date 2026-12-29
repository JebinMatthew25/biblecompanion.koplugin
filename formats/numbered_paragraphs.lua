--[[ Numbered paragraphs: each verse is a paragraph starting with a bold number,
     <p><b>16.</b>தேவன்…</p>, under chapter headings such as <h2>யோவான் 3</h2>
     (the Bible Society of India Tamil O.V. EPUB). ]]
local Bible = require("biblecompanion_bible")

return {
    name = "Numbered paragraphs (<b>16.</b> under chapter headings)",
    stops = { "<h1", "<h2" },
    -- finding a verse: the number that starts it, searched from its chapter
    search = function(ref) return ref.from .. "." end,
    marks = function(html, ctx)
        local marks = {}
        local heads = {}
        for at, inner in html:gmatch("()<h2[^>]*>(.-)</h2>") do
            local book, chapter = Bible.split_heading(Bible.text(inner))
            if chapter then heads[#heads + 1] = { at = at, book = book, chapter = chapter } end
        end
        for s, v, e in html:gmatch("()<p[^>]*>%s*<b[^>]*>%s*(%d+)%.?%s*</b>()") do
            local book, chapter = ctx.book, ctx.chapter
            for _, h in ipairs(heads) do
                if h.at < s then book, chapter = h.book or book, h.chapter end
            end
            marks[#marks + 1] = { s = s, e = e, book = book, chapter = chapter, verse = tonumber(v) }
        end
        return marks
    end,
}
