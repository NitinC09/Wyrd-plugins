-- Editing the selection by instruction: ask for what to change, see the proposed
-- change as a diff, and take it or leave it. Nothing is written until it is accepted.
local context = require("ai.context")
local linediff = require("ai.linediff")
local providers = require("ai.providers")

local M = {}

local SYSTEM = "You rewrite a piece of text as instructed. Reply with only the new "
  .. "version of the text given, with no explanation and no code fences. Keep what "
  .. "the instruction does not ask to change."

local options = {}
local host
local window, proposal

local function close()
  if window then wyrd.ui.close(window) end
  window, proposal = nil, nil
end

local STYLES = { add = "diff.plus", del = "diff.minus", same = "dim" }
local MARKS = { add = "+ ", del = "- ", same = "  " }

local function render()
  if not proposal then return end
  local _, height = wyrd.ui.size()
  local room = math.max(height - 8, 5)
  local rows = {}
  local added, removed = linediff.counts(proposal.changes)
  rows[1] = wyrd.ui.text(string.format("+%d -%d   a accept   q reject   j k scroll", added, removed), "title")
  for i = proposal.top, math.min(proposal.top + room - 1, #proposal.changes) do
    local change = proposal.changes[i]
    rows[#rows + 1] = wyrd.ui.text(MARKS[change.kind] .. change.text, STYLES[change.kind])
  end
  wyrd.ui.update(window, wyrd.ui.column(rows), proposal.window)
end

local function accept()
  local p = proposal
  local now = wyrd.buffer.selections()
  close()
  if not p then return end
  if wyrd.buffer.path() ~= p.path or #now ~= 1 or now[1].text ~= p.old then
    return wyrd.notify("ai: the selection changed meanwhile; nothing was edited")
  end
  wyrd.buffer.replace_selections(p.new)
  wyrd.notify("ai: edited the selection; u undoes it")
end

local function scroll(by)
  if not proposal then return end
  proposal.top = math.max(1, math.min(proposal.top + by, math.max(#proposal.changes, 1)))
  render()
end

local function show(old, new, path)
  local changes = linediff.diff(old, new)
  if not changes then
    return wyrd.notify("ai: the change is too long to show as a diff; nothing was edited")
  end
  if select(1, linediff.counts(changes)) + select(2, linediff.counts(changes)) == 0 then
    return wyrd.notify("ai: the model changed nothing")
  end
  proposal = {
    old = old,
    new = new,
    path = path,
    changes = changes,
    top = 1,
    window = {
      title = "ai edit",
      width = "80%",
      anchor = "center",
      keys = {
        a = accept,
        ["<ret>"] = accept,
        q = close,
        n = close,
        ["<esc>"] = close,
        j = function() scroll(1) end,
        k = function() scroll(-1) end,
      },
    },
  }
  window = wyrd.ui.open(wyrd.ui.text(""), proposal.window)
  render()
end

local function ask(instruction, old, path)
  local p = host.provider()
  if not p then return wyrd.notify("ai: no provider") end
  wyrd.notify("ai: asking…")
  local language = wyrd.buffer.language()
  local content = "Instruction: " .. instruction .. "\n\nFile: " .. path:match("([^/\\]+)$")
    .. (language and (" (" .. language .. ")") or "") .. "\n\nText:\n" .. old
  wyrd.async(function()
    local key, why = host.key(p)
    if key == false then return wyrd.notify("ai: " .. tostring(why)) end
    local config, err = providers.request(p, { { role = "user", content = content } }, SYSTEM, key)
    if not config then return wyrd.notify("ai: " .. tostring(err)) end
    local result = wyrd.run({ "curl", "--config", "-" }, { stdin = config })
    if result.code ~= 0 then
      return wyrd.notify("ai: " .. (result.stderr ~= "" and result.stderr or "curl failed"):gsub("%s+$", ""))
    end
    local reply, problem = providers.parse(p, result.stdout)
    if not reply then return wyrd.notify("ai: " .. tostring(problem)) end
    -- Only the text is wanted, without a fence or the end the model added.
    local new = context.clean(reply, linediff.LIMIT)
    if old:sub(-1) == "\n" then new = new .. "\n" end
    show(old, new, path)
  end)
end

--- Asks what to change in the selection, then proposes it.
function M.start()
  local path = wyrd.buffer.path()
  local ok, why = host.permit(path)
  if not ok then return wyrd.notify("ai: " .. why) end
  local selections = wyrd.buffer.selections()
  if #selections ~= 1 or selections[1].text == "" then
    return wyrd.notify("ai: select the text to change first (one selection)")
  end
  local old = selections[1].text
  wyrd.prompt("ai edit: ", function(instruction)
    instruction = instruction:gsub("^%s+", ""):gsub("%s+$", "")
    if instruction == "" then return end
    ask(instruction, old, path)
  end)
end

function M.setup(user, provider_api)
  options = user or {}
  host = provider_api
  wyrd.commands.add("ai-edit", function(args)
    if args ~= "" then
      local path = wyrd.buffer.path()
      local ok, why = host.permit(path)
      if not ok then return wyrd.notify("ai: " .. why) end
      local selections = wyrd.buffer.selections()
      if #selections ~= 1 or selections[1].text == "" then
        return wyrd.notify("ai: select the text to change first (one selection)")
      end
      return ask(args, selections[1].text, path)
    end
    M.start()
  end)
end

return M
