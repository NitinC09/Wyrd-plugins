-- The folder tree as a flat list of rows: pure, so it can be tested without Wyrd.
local M = {}

function M.join(dir, name)
  if dir:sub(-1) == "/" or dir:sub(-1) == "\\" then
    return dir .. name
  end
  return dir .. "/" .. name
end

function M.parent(dir)
  local up = dir:match("^(.*)[/\\][^/\\]+[/\\]?$")
  if up == nil then
    return nil
  end
  return up == "" and "/" or up
end

-- `ignore(dir, names)` says which of `names` in `dir` git ignores, as a set.
function M.new(root, list, show_hidden, ignore)
  return {
    root = root,
    list = list,
    ignore = ignore,
    hidden = show_hidden or false,
    ignored = false,
    open = {},
    cache = {},
  }
end

local function entries(tree, dir)
  local found = tree.cache[dir]
  if found == nil then
    local list, why = tree.list(dir)
    found = list or {}
    found.error = why
    if tree.ignore and #found > 0 then
      local names = {}
      for i, entry in ipairs(found) do
        names[i] = entry.name
      end
      local set = tree.ignore(dir, names) or {}
      for _, entry in ipairs(found) do
        entry.ignored = set[entry.name] or false
      end
    end
    tree.cache[dir] = found
  end
  return found
end

-- Rows in display order: { path, name, dir, depth, open }.
function M.rows(tree)
  local rows = {}
  local function walk(dir, depth)
    for _, entry in ipairs(entries(tree, dir)) do
      local shown = tree.hidden or entry.name:sub(1, 1) ~= "."
      if shown and entry.ignored and not tree.ignored then
        shown = false
      end
      if shown then
        local path = M.join(dir, entry.name)
        local open = entry.dir and tree.open[path] or false
        rows[#rows + 1] = { path = path, name = entry.name, dir = entry.dir, depth = depth, open = open }
        if open then
          walk(path, depth + 1)
        end
      end
    end
  end
  walk(tree.root, 0)
  return rows
end

function M.label(row)
  local mark = "  "
  if row.dir then
    mark = row.open and "▾ " or "▸ "
  end
  return string.rep("  ", row.depth) .. mark .. row.name .. (row.dir and "/" or "")
end

function M.toggle(tree, row)
  tree.open[row.path] = not tree.open[row.path] or nil
end

-- The row for `path`, opening the folders above it. Nil when it is not under the root.
function M.reveal(tree, path)
  local prefix = tree.root:gsub("[/\\]$", "") .. "/"
  local relative = path:gsub("\\", "/")
  if relative:sub(1, #prefix) ~= prefix then
    return nil
  end
  local dir = tree.root
  local rest = relative:sub(#prefix + 1)
  for name in rest:gmatch("([^/]+)/") do
    dir = M.join(dir, name)
    tree.open[dir] = true
  end
  for i, row in ipairs(M.rows(tree)) do
    if row.path:gsub("\\", "/") == relative then
      return i
    end
  end
end

function M.refresh(tree)
  tree.cache = {}
end

function M.error(tree)
  return entries(tree, tree.root).error
end

return M
