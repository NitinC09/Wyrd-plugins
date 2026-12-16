-- Runs the real git commands the plugin uses against a scratch repository.
package.path = "../lua/?.lua;../lua/?/init.lua;" .. package.path
local diff = require("review.diff")
local dir = assert(arg[1], "pass a scratch directory")

local function sh(cmd)
  local p = assert(io.popen(cmd .. " 2>&1"))
  local out = p:read("*a")
  p:close()
  return out
end
local function write(path, text)
  local f = assert(io.open(path, "w"))
  f:write(text)
  f:close()
end
local function read(path)
  local f = assert(io.open(path))
  local t = f:read("*a")
  f:close()
  return t
end

sh("rm -rf " .. dir .. " && mkdir -p " .. dir .. " && cd " .. dir .. " && git init -q && git config user.email t@t && git config user.name t")
local lines = {}
for i = 1, 30 do lines[i] = "line " .. i end
local original = table.concat(lines, "\n") .. "\n"
write(dir .. "/f.txt", original)
sh("cd " .. dir .. " && git add . && git commit -qm base")
lines[2] = "line two"
lines[28] = "line 28!"
write(dir .. "/f.txt", table.concat(lines, "\n") .. "\n")

local files = diff.parse(sh("cd " .. dir .. " && git diff --no-color --no-ext-diff --no-renames -U3"))
assert(#files == 1 and #files[1].hunks == 2, "two hunks")

-- Accept the second hunk: only it reaches the index.
local out = sh("cd " .. dir .. " && git apply --cached --whitespace=nowarn - <<'EOF'\n" .. diff.patch(files[1], files[1].hunks[2]) .. "EOF\n")
assert(out == "", out)
local staged = sh("cd " .. dir .. " && git diff --cached")
assert(staged:find("line 28!", 1, true) and not staged:find("line two", 1, true), staged)

-- Re-read: only the first hunk is left. Reject it; the file loses that change only.
files = diff.parse(sh("cd " .. dir .. " && git diff --no-color --no-ext-diff --no-renames -U3"))
assert(#files == 1 and #files[1].hunks == 1, "one hunk left")
local patch = diff.patch(files[1], files[1].hunks[1])
out = sh("cd " .. dir .. " && git apply -R --whitespace=nowarn - <<'EOF'\n" .. patch .. "EOF\n")
assert(out == "", out)
local now = read(dir .. "/f.txt")
assert(now:find("line 2\n", 1, true) and now:find("line 28!", 1, true), "second change stays")

-- Undo puts it back.
out = sh("cd " .. dir .. " && git apply --whitespace=nowarn - <<'EOF'\n" .. patch .. "EOF\n")
assert(out == "", out)
assert(read(dir .. "/f.txt"):find("line two", 1, true), "undone")
print("ok")
