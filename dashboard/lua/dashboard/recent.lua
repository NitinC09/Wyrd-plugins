-- Files opened recently, newest first, kept in Wyrd's data folder between runs.

local M = {}

local LIMIT = 100
local list = nil

local function store()
  local dir = wyrd.data_dir()
  return dir and (dir .. "/dashboard-recent.txt")
end

local function windows()
  return package.config:sub(1, 1) == "\\"
end

local function absolute(path)
  if path:sub(1, 1) == "/" or (windows() and path:match("^%a:[\\/]")) then
    return path
  end
  local cwd = os.getenv("PWD")
  return cwd and (cwd .. "/" .. path:gsub("^%./", "")) or path
end

local function load()
  list = {}
  local file = store() and io.open(store(), "r")
  if not file then
    return
  end
  for line in file:lines() do
    local time, path = line:match("^(%d+)\t(.+)$")
    if time then
      list[#list + 1] = { time = tonumber(time), path = path }
    end
  end
  file:close()
end

local function save()
  local path = store()
  if not path then
    return
  end
  -- Written beside the old file and moved over it, so a crash leaves one whole.
  local file = io.open(path .. ".new", "w")
  if not file then
    return
  end
  for _, entry in ipairs(list) do
    file:write(entry.time, "\t", entry.path, "\n")
  end
  file:close()
  os.rename(path .. ".new", path)
end

-- The recent files that still exist, newest first.
function M.files()
  if not list then
    load()
  end
  local found = {}
  for _, entry in ipairs(list) do
    local file = io.open(entry.path, "r")
    if file then
      file:close()
      found[#found + 1] = entry
    end
  end
  return found
end

function M.add(path)
  if not list then
    load()
  end
  path = absolute(path)
  for i = #list, 1, -1 do
    if list[i].path == path then
      table.remove(list, i)
    end
  end
  table.insert(list, 1, { time = os.time(), path = path })
  while #list > LIMIT do
    table.remove(list)
  end
  save()
end

return M
