package.path = "../lua/?.lua;../lua/?/init.lua;" .. package.path
local diff = require("review.diff")

local text = [[
diff --git a/src/a.lua b/src/a.lua
index 1111111..2222222 100644
--- a/src/a.lua
+++ b/src/a.lua
@@ -1,3 +1,4 @@ local x
 one
-two
+two!
+two and a half
 three
@@ -10,2 +11,2 @@
 ten
-eleven
+eleven!
diff --git a/img.png b/img.png
index 3333333..4444444 100644
Binary files a/img.png and b/img.png differ
diff --git a/space name.txt b/space name.txt
--- a/space name.txt
+++ b/space name.txt
@@ -1 +1 @@
-a
\ No newline at end of file
+b
\ No newline at end of file
]]
local files = diff.parse(text)
assert(#files == 3, #files)
assert(files[1].path == "src/a.lua" and #files[1].hunks == 2)
local h = files[1].hunks[1]
assert(h.old == 1 and h.new == 1 and h.added == 2 and h.removed == 1, "counts")
assert(files[1].hunks[2].new == 11)
assert(files[2].binary and #files[2].hunks == 0)
assert(files[3].path == "space name.txt" and #files[3].hunks == 1)
assert(#files[3].hunks[1].lines == 4, "no-newline marker stays in the hunk")
assert(diff.count(files) == 3)

local patch = diff.patch(files[1], files[1].hunks[2])
assert(patch:find("^diff %-%-git a/src/a.lua b/src/a.lua\nindex .-\n%-%-%- a/src/a.lua\n%+%+%+ b/src/a.lua\n@@ %-10,2 %+11,2 @@\n ten\n"), patch)
assert(not patch:find("two!", 1, true), "only the one hunk")
assert(patch:sub(-1) == "\n")
assert(#diff.parse("") == 0)
print("ok")
