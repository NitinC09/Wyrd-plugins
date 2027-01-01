package.path = "../lua/?.lua;../lua/?/init.lua;" .. package.path
local linediff = require("ai.linediff")

local function show(changes)
  local out = {}
  for _, c in ipairs(changes) do out[#out + 1] = (c.kind == "add" and "+" or c.kind == "del" and "-" or " ") .. c.text end
  return table.concat(out, "|")
end

assert(show(linediff.diff("a\nb\nc\n", "a\nB\nc\n")) == " a|-b|+B| c", show(linediff.diff("a\nb\nc\n", "a\nB\nc\n")))
assert(show(linediff.diff("a\n", "a\n")) == " a")
assert(show(linediff.diff("", "x\ny")) == "+x|+y", show(linediff.diff("", "x\ny")))
local added, removed = linediff.counts(linediff.diff("a\nb\n", "b\nc\nd\n"))
assert(added == 2 and removed == 1, added .. " " .. removed)
assert(linediff.diff(string.rep("x\n", 2000), "y") == nil)
print("ok")
