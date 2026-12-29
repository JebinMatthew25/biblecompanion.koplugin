# Bible formats

Each file here teaches Bible Companion one way a Bible EPUB marks its verses. It
tries them all on a selection and remembers which one works for each Bible.

To support another Bible, add one file. It returns a table:

```lua
local Bible = require("biblecompanion_bible")   -- helpers: Bible.text, Bible.split_heading,
                                            -- Bible.Books.find("The Gospel According to John") -> "JHN"
return {
    name = "Short description",

    -- Every verse marker in html, in order. html is the HTML around the selection
    -- (about a page before to two pages after), as KOReader gives it: ids may carry a
    -- prefix ("_doc_fragment_59_ v43003016"). "\1" and "\2" in it mark where the
    -- selection starts and ends; your patterns should not need to care.
    --   s       first byte of the marker (the verse belongs to the text after it)
    --   e       first byte after the marker (where the verse text starts)
    --   verse   the verse number
    --   chapter, book ("JHN"): if the marker or a heading in html tells; otherwise
    --           leave them out and ctx.chapter / ctx.book (from the book's table of
    --           contents) are used.
    marks = function(html, ctx)
        local marks = {}
        -- for s, v, e in html:gmatch(...) do marks[#marks + 1] = { s = s, e = e, verse = tonumber(v) } end
        return marks
    end,

    -- Optional: Lua patterns of elements that are not verse text (section headings,
    -- footnote marks), removed from verse texts.
    skip = { '<p class="heading"[^>]*>.-</p>' },

    -- Optional: plain strings where a verse's text must end at the latest (the start of
    -- the next chapter or book).
    stops = { "<h2" },

    -- To open a verse in this Bible (the parallel jump), one of:
    -- the id the verse carries in the EPUB ...
    anchor = function(ref) return "v43003016" end,
    -- ... or the text that starts it, searched from its chapter's (or book's) entry in
    -- the table of contents up to the next entry: "3:16 ", "16."
    search = function(ref) return ref.chapter .. ":" .. ref.from .. " " end,
}
```

`marks` is also used on a whole chapter's file to show a passage in a popup (from a
reference in any book), so it should not depend on a selection being there.

The core does the rest: which markers start and end the selection, the verse texts, the
reference, and reading further back when the chapter heading is out of reach.

Test a new format with real HTML: add cases to `tests/run.lua` (see the existing ones),
then `luajit tests/run.lua yourbible=path/to/bible.epub`.
