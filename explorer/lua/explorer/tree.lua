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

function M.new(root, list, show_hidden)
  return { root = root, list = list, hidden = show_hidden or false, open = {}, cache = {} }
end

local function entries(tree, dir)
  local found = tree.cache[dir]
  if found == nil then
    local list, why = tree.list(dir)
    found = list or {}
    found.error = why
    tree.cache[dir] = found
  end
  return found
end

-- Rows in display order: { path, name, dir, depth, open }.
function M.rows(tree)
  local rows = {}
  local function walk(dir, depth)
    for _, entry in ipairs(entries(tree, dir)) do
      if tree.hidden or entry.name:sub(1, 1) ~= "." then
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

function M.refresh(tree)
  tree.cache = {}
end

function M.error(tree)
  return entries(tree, tree.root).error
end

return M
