-- What git says about the projects recent files belong to. With Wyrd 0.4 and
-- later, git runs in the background and these functions wait inside wyrd.async;
-- on 0.3 they run git through io.popen and the editor waits.

local M = {}

local windows = package.config:sub(1, 1) == "\\"

local function exists(path)
  local file = io.open(path, "r")
  if file then
    file:close()
    return true
  end
  return false
end

local function parent(dir)
  return dir:match("^(.*)[/\\][^/\\]+$")
end

-- The folder holding `.git` at or above `path`, if there is one.
function M.root(path)
  local dir = parent(path)
  while dir and dir ~= "" do
    if exists(dir .. "/.git/HEAD") or exists(dir .. "/.git") then
      return dir
    end
    dir = parent(dir)
  end
  return nil
end

-- `dir` quoted for the shell, or nil if it cannot be quoted safely. Only for
-- io.popen; wyrd.run takes a list and needs no quoting.
local function quote(dir)
  if windows then
    if dir:find('["%%!^&|<>]') then
      return nil
    end
    return '"' .. dir .. '"'
  end
  return "'" .. dir:gsub("'", "'\\''") .. "'"
end

-- Whether git runs in the background: Wyrd 0.4 and later.
M.background = wyrd.run ~= nil and wyrd.async ~= nil

-- git's output for `args` in `dir`, or nil if it failed.
local function run(dir, args)
  if M.background then
    local argv = { "git" }
    for _, arg in ipairs(args) do
      argv[#argv + 1] = arg
    end
    local result = wyrd.run(argv, { cwd = dir })
    return result.code == 0 and result.stdout or nil
  end
  local quoted = quote(dir)
  if not quoted then
    return nil
  end
  local quiet = windows and " 2>NUL" or " 2>/dev/null"
  local pipe = io.popen("git -C " .. quoted .. " " .. table.concat(args, " ") .. quiet)
  if not pipe then
    return nil
  end
  local out = pipe:read("*a")
  pipe:close()
  return out
end

-- Branch, changed files and commits ahead of upstream for the repository at `dir`.
function M.status(dir)
  local out = run(dir, { "status", "--porcelain=v1", "--branch" })
  local info = { branch = "?", dirty = 0, ahead = 0 }
  if not out then
    return info
  end
  for line in out:gmatch("[^\n]+") do
    if line:sub(1, 2) == "##" then
      info.branch = line:match("^## No commits yet on (%S+)")
        or line:match("^## ([^%.%s]+)")
        or info.branch
      info.ahead = tonumber(line:match("ahead (%d+)")) or 0
    else
      info.dirty = info.dirty + 1
    end
  end
  return info
end

-- Commits a day over the last `days` days in the repository at `dir`, by
-- "YYYY-MM-DD", and their total.
function M.activity(dir, days)
  local out = run(dir, { "log", "--since=" .. days .. ".days", "--format=%ad", "--date=short" })
  local counts, total = {}, 0
  for day in (out or ""):gmatch("%d%d%d%d%-%d%d%-%d%d") do
    counts[day] = (counts[day] or 0) + 1
    total = total + 1
  end
  return counts, total
end

return M
