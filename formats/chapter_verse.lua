--[[ Chapter:verse in the text: each verse starts with "3:16 " (Project Gutenberg's
     King James Bible and many plain-text Bibles). The book comes from the last book
     heading (<h1>/<h2>) before the verse, or from the table of contents. ]]
local Bible = require("biblecompanion_bible")

return {
    name = "Chapter:verse in the text (3:16 …)",
    stops = { "<h1", "<h2" },
    -- finding a verse: the text that starts it, searched from its book or chapter
    search = function(ref) return ref.chapter .. ":" .. ref.from .. " " end,
    marks = function(html, ctx)
        local marks = {}
        -- book headings in this HTML, by position
        local heads = {}
        for at, inner in html:gmatch("()<h[12][^>]*>(.-)</h[12]>") do
            local book = Bible.Books.find(Bible.text(inner))
            if book then heads[#heads + 1] = { at = at, book = book } end
        end
        -- "3:16 " at the start of a paragraph or after a space, followed by a letter
        for at, c, v, e in html:gmatch("()(%d+):(%d+)%s+()") do
            local before = html:sub(math.max(1, at - 6), at - 1):gsub("[\1\2]", "")
            -- the first character of the verse, past any tags or selection marks
            local next_char = html:sub(e, e + 200):gsub("<[^>]*>", ""):gsub("[\1\2%s]", ""):sub(1, 1)
            -- after a tag or any space (the files may have \r\n line ends), before a word
            if (before:match(">%s*$") or before:match("%s$")) and next_char:match("[%a\128-\255\"(%[]") then
                local book = ctx.book
                for _, h in ipairs(heads) do if h.at < at then book = h.book end end
                marks[#marks + 1] = { s = at, e = e, book = book, chapter = tonumber(c), verse = tonumber(v) }
            end
        end
        return marks
    end,
}
