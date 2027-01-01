-- Marks in the line-number gutter for the lines that differ from git's last
-- commit: added, changed and removed, in the theme's diff colours.
local hunks = require("gitgutter.hunks")

local M = {}

local enabled = true
local pending

local function dirname(path)
  return path:match("^(.*)[/\\][^/\\]+$") or "."
end

local function basename(path)
  return path:match("([^/\\]+)$")
end

-- Works out the signs for `path`, whose text is `text`, and shows them.
local function refresh(path, text)
  wyrd.async(function()
    local dir = dirname(path)
    local old = wyrd.run({ "git", "show", "HEAD:./" .. basename(path) }, { cwd = dir })
    if old.code ~= 0 then
      -- Not in a repository, not committed yet, or no commit: nothing to compare.
      wyrd.gutter.set(path, nil)
      return
    end
    local head = os.tmpname()
    local file = io.open(head, "wb")
    if not file then
      return
    end
    file:write(old.stdout)
    file:close()
    local diff = wyrd.run(
      { "git", "diff", "--no-index", "--no-color", "-U0", "--", head, "-" },
      { cwd = dir, stdin = text }
    )
    os.remove(head)
    -- Exit code 1 only says the texts differ.
    if diff.code == nil or diff.code > 1 then
      return
    end
    wyrd.gutter.set(path, hunks.signs("\n" .. diff.stdout))
  end)
end

local function update()
  if not enabled then
    return
  end
  local path = wyrd.buffer.path()
  if not path then
    return
  end
  -- Typing in insert mode changes the text many times a second; wait for a pause.
  if pending then
    pending:stop()
  end
  local text = wyrd.buffer.text()
  pending = wyrd.defer(150, function()
    pending = nil
    refresh(path, text)
  end)
end

function M.toggle()
  enabled = not enabled
  local path = wyrd.buffer.path()
  if enabled then
    update()
  elseif path then
    wyrd.gutter.set(path, nil)
  end
  wyrd.notify("git gutter " .. (enabled and "on" or "off"))
end

function M.setup(options)
  options = options or {}
  if not wyrd.gutter then
    wyrd.notify("gitgutter needs a newer Wyrd (wyrd.gutter is missing)")
    return
  end
  wyrd.events.on("open", update)
  wyrd.events.on("save", update)
  -- Leaving insert mode is when the text has settled.
  wyrd.events.on("mode", function(mode)
    if mode ~= "insert" then
      update()
    end
  end)
  wyrd.commands.add("gitgutter", M.toggle)
  -- The file given on the command line is opened after the config has run.
  wyrd.defer(300, update)
end

return M
