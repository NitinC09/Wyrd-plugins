-- Marks in the line-number gutter for the lines that differ from git's last
-- commit: added, changed and removed, in the theme's diff colours.
local hunks = require("gitgutter.hunks")

local M = {}

local enabled = true
local pending
-- The marks last set, by file, for jumping between them.
local shown = {}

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
      shown[path] = nil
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
    local signs = hunks.signs("\n" .. diff.stdout)
    shown[path] = signs
    wyrd.gutter.set(path, signs)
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

-- The line the cursor is on, from 1.
local function cursor_line()
  local selection = wyrd.buffer.selections()[1]
  local before = wyrd.buffer.text():sub(1, selection.from)
  return select(2, before:gsub("\n", "")) + 1
end

-- Goes to the next or previous change, or the last or first one.
local function jump(where)
  local path = wyrd.buffer.path()
  local starts = hunks.starts(shown[path or ""] or {})
  if #starts == 0 then
    return wyrd.notify("no changes")
  end
  local line
  if where == "first" then
    line = starts[1]
  elseif where == "last" then
    line = starts[#starts]
  else
    line = hunks.step(starts, cursor_line(), where == "next")
  end
  if line then
    wyrd.cmd("goto " .. line)
  else
    wyrd.notify("no more changes")
  end
end

function M.toggle()
  enabled = not enabled
  local path = wyrd.buffer.path()
  if enabled then
    update()
  elseif path then
    shown[path] = nil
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
  if options.keys ~= false then
    local keys = { next = "]g", prev = "[g", first = "[G", last = "]G" }
    for name, key in pairs(options.keys or {}) do
      keys[name] = key
    end
    wyrd.keymap.set("normal", keys.next, function() jump("next") end, "next change")
    wyrd.keymap.set("normal", keys.prev, function() jump("prev") end, "previous change")
    wyrd.keymap.set("normal", keys.first, function() jump("first") end, "first change")
    wyrd.keymap.set("normal", keys.last, function() jump("last") end, "last change")
  end
  -- The file given on the command line is opened after the config has run.
  wyrd.defer(300, update)
end

return M
