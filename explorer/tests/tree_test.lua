package.path = "../lua/?.lua;../lua/?/init.lua;" .. package.path
local tree = require("explorer.tree")

local disk = {
  ["/p"] = { { name = "src", dir = true }, { name = ".git", dir = true }, { name = "a.txt" } },
  ["/p/src"] = { { name = "lib", dir = true }, { name = "main.rs" } },
  ["/p/src/lib"] = { { name = "x.rs" } },
}
local lists = 0
local function list(dir)
  lists = lists + 1
  return disk[dir], disk[dir] == nil and dir .. ": no such folder" or nil
end

assert(tree.parent("/p/src") == "/p" and tree.parent("/p") == "/" and tree.parent("/") == nil)
assert(tree.join("/p", "a") == "/p/a" and tree.join("/", "a") == "/a")

local t = tree.new("/p", list)
local rows = tree.rows(t)
assert(#rows == 2 and rows[1].name == "src" and rows[2].name == "a.txt", "hidden entries are left out")
assert(tree.label(rows[1]) == "▸ src/" and tree.label(rows[2]) == "  a.txt")

tree.toggle(t, rows[1])
tree.toggle(t, tree.rows(t)[2])
rows = tree.rows(t)
local names = {}
for i, row in ipairs(rows) do names[i] = tree.label(row) end
assert(table.concat(names, "|") == "▾ src/|  ▾ lib/|      x.rs|    main.rs|  a.txt", table.concat(names, "|"))

tree.toggle(t, rows[1])
assert(#tree.rows(t) == 2, "closing a folder hides what it holds")
local before = lists
tree.rows(t)
assert(lists == before, "listings are kept until refreshed")
tree.refresh(t)
tree.rows(t)
assert(lists > before)

t.hidden = true
assert(#tree.rows(t) == 3)
local missing = tree.new("/nope", list)
assert(#tree.rows(missing) == 0 and tree.error(missing):find("no such folder"))
print("ok")

-- Ignored entries are left out unless asked for, and the file being edited is found.
local ignoring = tree.new("/p", list, false, function(_, names)
  local set = {}
  for _, name in ipairs(names) do set[name] = name == "a.txt" or nil end
  return set
end)
assert(#tree.rows(ignoring) == 1 and tree.rows(ignoring)[1].name == "src")
ignoring.ignored = true
assert(#tree.rows(ignoring) == 2)
local reveal = tree.new("/p", list)
local at = tree.reveal(reveal, "/p/src/lib/x.rs")
assert(at == 3 and tree.rows(reveal)[at].name == "x.rs", tostring(at))
assert(tree.reveal(reveal, "/elsewhere/x.rs") == nil)
print("ok")
