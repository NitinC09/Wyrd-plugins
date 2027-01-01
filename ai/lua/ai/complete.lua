-- Inline completion: a suggestion dimmed after the cursor once typing pauses, taken
-- with Tab, and cycled with Alt-] and Alt-[. Off until enabled for a file, and never
-- for files whose names suggest secrets. The model is asked in the background, and the
-- request is dropped the moment the text changes again.
local context = require("ai.context")
local providers = require("ai.providers")

local M = {}

local SYSTEM = "You are a code completion engine inside a text editor. The cursor is "
  .. "marked <CURSOR>. Reply with only the text to insert at the cursor: no explanation, "
  .. "no code fences, and none of the text around the cursor repeated. Keep it short, "
  .. "usually the rest of the line or a few lines. If nothing fits, reply with nothing."

local options = {}
local host
local on = {} -- paths completion was enabled for
local serial = 0 -- changes with every edit, so an old answer is told apart
local timer, job
local shown = { list = {}, index = 0 }

local function cancel()
  serial = serial + 1
  if timer then
    timer:stop()
    timer = nil
  end
  if job then
    job.kill()
    job = nil
  end
end

local function enabled(path)
  if not path or not context.allowed(path, options.deny) then return false end
  return options.enable == true or on[path] == true
end

local function show(text)
  wyrd.ghost.set(text)
end

local function ask(avoid)
  local selections = wyrd.buffer.selections()
  local path = wyrd.buffer.path()
  if #selections ~= 1 or wyrd.mode() ~= "insert" or not enabled(path) then return end
  local p = host.provider()
  if not p then return end
  local before, after = context.split(
    wyrd.buffer.text(),
    selections[1].cursor,
    options.before or 6000,
    options.after or 2000
  )
  if before:match("^%s*$") or not context.at_line_end(after) then return end
  local mine = serial
  -- Where the request was made; a reply for anywhere else is not shown.
  local where = { path = path, cursor = selections[1].cursor }
  local language = wyrd.buffer.language()
  local content = "File: " .. path:match("([^/\\]+)$") .. (language and (" (" .. language .. ")") or "")
    .. "\n\n" .. before .. "<CURSOR>" .. after
  local system = SYSTEM
  if avoid and #avoid > 0 then
    system = system .. " Give a different completion from these:\n" .. table.concat(avoid, "\n---\n")
  end
  -- A short answer is all that is wanted.
  local limited = setmetatable({ max_tokens = options.max_tokens or 200 }, { __index = p })
  wyrd.async(function()
    local key, why = host.key(p)
    if key == false then
      if mine == serial then wyrd.notify("ai: " .. tostring(why)) end
      return
    end
    local config, err = providers.request(limited, { { role = "user", content = content } }, system, key)
    if not config then
      if mine == serial then wyrd.notify("ai: " .. tostring(err)) end
      return
    end
    if mine ~= serial then return end
    job = wyrd.run({ "curl", "--config", "-" }, { stdin = config }, function(result)
      job = nil
      if mine ~= serial or result.code ~= 0 then return end
      local now = wyrd.buffer.selections()[1]
      if wyrd.buffer.path() ~= where.path or not now or now.cursor ~= where.cursor then return end
      local reply = providers.parse(p, result.stdout)
      local text = reply and context.clean(reply, options.lines or 12) or ""
      if text == "" then return end
      shown.list[#shown.list + 1] = text
      shown.index = #shown.list
      show(text)
    end)
  end)
end

-- Every change starts the wait again, and drops what was suggested.
local function changed()
  cancel()
  shown = { list = {}, index = 0 }
  if wyrd.mode() == "insert" and enabled(wyrd.buffer.path()) then
    timer = wyrd.defer(options.delay or 400, function()
      timer = nil
      ask()
    end)
  end
end

local function step(by)
  if wyrd.mode() ~= "insert" or not enabled(wyrd.buffer.path()) then return end
  local next_index = shown.index + by
  if shown.list[next_index] then
    shown.index = next_index
    show(shown.list[next_index])
  elseif by > 0 then
    cancel()
    ask(shown.list)
  end
end

--- Turns completion on or off for the file being edited.
function M.toggle(arg)
  local path = wyrd.buffer.path()
  if not path then return wyrd.notify("ai: completion needs a file") end
  if not context.allowed(path, options.deny) then
    return wyrd.notify("ai: this file name is on the list of files never sent")
  end
  local want = arg == "on" or (arg ~= "off" and not on[path])
  on[path] = want or nil
  if not want then
    cancel()
    show(nil)
  end
  wyrd.notify("ai: completion " .. (want and "on" or "off") .. " for this file")
end

function M.setup(user, provider_api)
  options = user or {}
  host = provider_api
  wyrd.events.on("change", changed)
  wyrd.events.on("mode", function(mode)
    if mode ~= "insert" then
      cancel()
      show(nil)
    end
  end)
  wyrd.commands.add("ai-complete", M.toggle)
  if options.keys ~= false then
    local keys = { next = "<A-]>", prev = "<A-\\>" }
    for name, key in pairs(options.keys or {}) do keys[name] = key end
    wyrd.keymap.set("insert", keys.next, function() step(1) end, "ai: next suggestion")
    wyrd.keymap.set("insert", keys.prev, function() step(-1) end, "ai: previous suggestion")
  end
end

return M
