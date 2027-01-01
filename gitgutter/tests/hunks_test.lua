package.path = "../lua/?.lua;../lua/?/init.lua;" .. package.path
local hunks = require("gitgutter.hunks")

local function lines(signs)
  local out = {}
  for _, s in ipairs(signs) do out[#out + 1] = s.line .. ":" .. s.style end
  return table.concat(out, " ")
end

local diff = [[

diff --git a/x b/y
--- a/x
+++ b/y
@@ -2,0 +3,2 @@
+a
+b
@@ -5,2 +7 @@
-c
-d
+e
@@ -9 +10,0 @@
-gone
@@ -0,0 +1 @@
+top
]]
local got = lines(hunks.signs("\n" .. diff))
assert(got == "3:diff.plus 4:diff.plus 7:diff.delta 11:diff.minus 1:diff.plus", got)
assert(#hunks.signs("") == 0)
assert(lines(hunks.signs("\n@@ -1 +0,0 @@\n-x\n")) == "1:diff.minus")

local starts = hunks.starts({ { line = 4 }, { line = 3 }, { line = 7 }, { line = 1 } })
assert(table.concat(starts, ",") == "1,3,7", table.concat(starts, ","))
assert(hunks.step(starts, 1, true) == 3 and hunks.step(starts, 7, true) == nil)
assert(hunks.step(starts, 4, false) == 3 and hunks.step(starts, 1, false) == nil)
print("ok")
