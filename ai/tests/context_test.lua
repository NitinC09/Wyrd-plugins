package.path = "../lua/?.lua;../lua/?/init.lua;" .. package.path
local context = require("ai.context")

local function eq(a, b, what)
  if a ~= b then error(string.format("%s: expected %q, got %q", what, tostring(b), tostring(a)), 2) end
end

assert(context.allowed("/home/u/project/main.rs"))
assert(not context.allowed("/home/u/project/.env"))
assert(not context.allowed("/home/u/.ssh/config"))
assert(not context.allowed("/p/Secrets.lua"))
assert(not context.allowed("/p/ok.txt", { "ok" }))
assert(not context.allowed(nil))

eq(context.byte_after("héllo", 2), 3, "bytes after two characters")
eq(context.byte_after("abc", 10), 3, "past the end")
local before, after = context.split("héllo wörld", 6, 100, 100)
eq(before, "héllo ", "before")
eq(after, "wörld", "after")
before, after = context.split("aéb", 2, 1, 100)
eq(before, "", "a cut never lands inside a character")
before, after = context.split("abcdef", 3, 2, 2)
eq(before, "bc", "before is cut at the far end")
eq(after, "de", "after is cut at the far end")

assert(context.at_line_end("") and context.at_line_end("  \nnext") and not context.at_line_end("x\n"))
eq(context.clean("```lua\nlocal x = 1\n```", 10), "local x = 1", "fence")
eq(context.clean("a\nb\nc\nd", 2), "a\nb", "lines")
eq(context.clean("x<CURSOR>  \n", 5), "x", "marker and trailing blanks")
eq(context.clean("  \n", 5), "", "nothing")
print("ok")
