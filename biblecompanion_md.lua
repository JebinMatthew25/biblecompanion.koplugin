--[[--
Minimal Markdown for reflections: **bold**, *italic*, `code`, # headings, - or *
bullets (indented ones nest), 1. numbered lists, > quotes. Line breaks and leading
spaces are kept, so a hand-drawn family tree stays as drawn.

    Md.plain(text)  for the sticky notes: bullets as •, the marks hidden
    Md.html(text)   for the full reflection
--]]--

local M = {}

local function inline_plain(s)
    return (s:gsub("%*%*(.-)%*%*", "%1"):gsub("__(.-)__", "%1"):gsub("%*([^%s*].-)%*", "%1")
        :gsub("_([^%s_].-)_", "%1"):gsub("`(.-)`", "%1"))
end

function M.plain(text)
    local out = {}
    for line in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do
        local indent, rest = line:match("^(%s*)[-*+•]%s+(.*)$")
        if indent then line = indent .. "• " .. rest
        else line = line:gsub("^#+%s*", ""):gsub("^>%s?", "") end
        out[#out + 1] = inline_plain(line)
    end
    while out[#out] == "" do out[#out] = nil end
    return table.concat(out, "\n")
end

local function escape(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

local function inline_html(s)
    s = escape(s)
    s = s:gsub("`(.-)`", "<code>%1</code>")
    s = s:gsub("%*%*(.-)%*%*", "<b>%1</b>"):gsub("__(.-)__", "<b>%1</b>")
    s = s:gsub("%*([^%s*].-)%*", "<i>%1</i>"):gsub("_([^%s_].-)_", "<i>%1</i>")
    -- leading spaces kept (trees, poems)
    s = s:gsub("^( +)", function(sp) return ("&#160;"):rep(#sp) end)
    return s
end

function M.html(text)
    local out, para, list = {}, {}, nil
    local function flush_para()
        if #para > 0 then out[#out + 1] = "<p>" .. table.concat(para, "<br/>") .. "</p>"; para = {} end
    end
    local function close_list()
        if list then out[#out + 1] = "</" .. list .. ">"; list = nil end
    end
    for line in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do
        local indent, bullet = line:match("^(%s*)[-*+•]%s+(.*)$")
        local nindent, num, item = line:match("^(%s*)(%d+)[.)]%s+(.*)$")
        local level, heading = line:match("^(#+)%s+(.*)$")
        local quote = line:match("^>%s?(.*)$")
        if bullet or item then
            flush_para()
            local kind = bullet and "ul" or "ol"
            if list ~= kind then close_list(); out[#out + 1] = "<" .. kind .. ">"; list = kind end
            local depth = #(bullet and indent or nindent)
            out[#out + 1] = string.format('<li style="margin-left:%.1fem">', depth * 0.6) .. inline_html(bullet or item) .. "</li>"
        elseif heading then
            flush_para(); close_list()
            local h = math.min(#level + 2, 6)
            out[#out + 1] = "<h" .. h .. ">" .. inline_html(heading) .. "</h" .. h .. ">"
        elseif quote then
            flush_para(); close_list()
            out[#out + 1] = "<blockquote>" .. inline_html(quote) .. "</blockquote>"
        elseif line:match("^%s*$") then
            flush_para(); close_list()
        else
            close_list()
            para[#para + 1] = inline_html(line)
        end
    end
    flush_para(); close_list()
    return table.concat(out, "\n")
end

return M
