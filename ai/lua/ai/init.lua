-- Ask AI models from inside Wyrd: local ones through Ollama, or any OpenAI-style or
-- Anthropic API. Answers show in a window you can scroll, insert from, or use to
-- replace the selection. See README.md.
local providers = require("ai.providers")
local context = require("ai.context")

local M = {}

local state = {
  providers = {},
  current = "ollama",
  history = {},
  answer = nil, -- the last reply, as { text = string, header = string }
  window = nil,
  selected = 1,
  lines = {},
  keys = nil,
}

local SYSTEM = "You are a coding assistant inside the Wyrd text editor. Be concise. "
  .. "Put code in fenced blocks, and give only the code a user would paste when they ask for a change."

local MAX_CONTEXT = 60000

--- Whether the file may be sent to a provider: not a file whose name suggests secrets,
--- and not in a project whose own config is not trusted.
local function permit(path)
  if not path then return false, "this buffer has no file" end
  if not context.allowed(path, state.deny) then
    return false, "this file name is on the list of files never sent"
  end
  if wyrd.workspace_trusted and not wyrd.workspace_trusted() then
    return false, "this project is not trusted yet; :trust it first"
  end
  return true
end

local function provider()
  return state.providers[state.current]
end

-- Breaks `text` into lines of at most `width` cells, at spaces where it can.
local function wrap(text, width)
  local out = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    line = line:gsub("\t", "    ")
    if #line <= width then
      out[#out + 1] = line
    else
      while #line > width do
        local cut = line:sub(1, width):match(".*()%s") or width
        if cut < 2 then cut = width end
        out[#out + 1] = line:sub(1, cut - 1)
        line = line:sub(cut):gsub("^%s+", "")
      end
      out[#out + 1] = line
    end
  end
  return out
end

--- The first fenced code block of `text`, or all of it when there is none.
function M.code_of(text)
  local block = text:match("```[^\n]*\n(.-)\n?```")
  return block or text
end

local function close()
  if state.window then
    wyrd.ui.close(state.window)
    state.window = nil
  end
end

local function render(header, body, hint)
  local columns, rows = wyrd.ui.size()
  local width = math.max(30, math.floor(columns * 0.8) - 6)
  local height = math.max(8, math.floor(rows * 0.7))
  state.lines = wrap(body, width)
  state.selected = math.min(state.selected, math.max(#state.lines, 1))
  local content = wyrd.ui.column({
    wyrd.ui.text(header, "accent"),
    wyrd.ui.list(state.lines, state.selected),
    wyrd.ui.text(hint or "", "dim"),
  })
  local options = {
    title = "ai",
    width = "80%",
    height = height + 3,
    dim = true,
    keys = state.keys,
  }
  if state.window and wyrd.ui.update(state.window, content, options) then return end
  state.window = wyrd.ui.open(content, options)
end

local HINT = "j/k scroll  r replace selection  i insert  n new chat  q close   :ai <message> to go on"

local function scroll(by)
  return function()
    if not state.answer then return end
    state.selected = math.max(1, math.min(#state.lines, state.selected + by))
    render(state.answer.header, state.answer.text, HINT)
  end
end

local function selection_text()
  local parts = {}
  for _, s in ipairs(wyrd.buffer.selections()) do
    if s.to - s.from > 1 then parts[#parts + 1] = s.text end -- a bare cursor selects one character
  end
  return #parts > 0 and table.concat(parts, "\n") or nil
end

local function use(replace)
  return function()
    if not state.answer then return end
    local code = M.code_of(state.answer.text)
    close()
    if replace then
      wyrd.buffer.replace_selections(code)
    else
      wyrd.buffer.insert(code)
    end
  end
end

function M.new_chat()
  state.history = {}
  state.answer = nil
  state.selected = 1
  close()
  wyrd.notify("ai: new conversation")
end

state.keys = {
  j = scroll(1),
  k = scroll(-1),
  ["<down>"] = scroll(1),
  ["<up>"] = scroll(-1),
  ["<C-d>"] = scroll(10),
  ["<C-u>"] = scroll(-10),
  r = use(true),
  i = use(false),
  n = M.new_chat,
  q = close,
  ["<esc>"] = close,
}

-- Keys come from an environment variable (`key_env`) or the output of a command
-- (`key_cmd`, a list such as { "pass", "show", "openai" }, run without a shell). They
-- are kept in memory only, never written anywhere, and never shown in messages.
-- Returns the key, nil for a provider that needs none, or false and why not.
local function key_of(p)
  if p.key_cache then return p.key_cache end
  local raw
  if p.key_env then
    raw = os.getenv(p.key_env)
    if not raw or raw == "" then
      if not p.key_cmd then return false, "set " .. p.key_env .. " in the environment Wyrd starts from" end
      raw = nil
    end
  end
  if not raw and p.key_cmd then
    local result = wyrd.run(p.key_cmd)
    if result.code ~= 0 then return false, "key_cmd failed" end
    raw = result.stdout
  end
  if not raw then return nil end
  local key = providers.clean_key(raw)
  if not key then return false, "the key is empty or has spaces or line breaks in it" end
  p.key_cache = key
  return key
end

--- Asks the current model. `context` is text to put before the question.
function M.ask(prompt, context)
  prompt = prompt:gsub("^%s+", ""):gsub("%s+$", "")
  if prompt == "" then
    wyrd.notify("ai: :ai <message>")
    return
  end
  local p = provider()
  if not p then
    wyrd.notify("ai: no provider " .. tostring(state.current))
    return
  end
  local content = prompt
  if context then content = context .. "\n\n" .. prompt end
  local messages = {}
  for _, m in ipairs(state.history) do messages[#messages + 1] = m end
  messages[#messages + 1] = { role = "user", content = content }

  local path = wyrd.buffer.path()
  local system = SYSTEM
  if path then
    system = system .. " The user is editing " .. path
    local language = wyrd.buffer.language()
    system = system .. (language and (" (" .. language .. ").") or ".")
  end
  local problem = providers.check(p)
  if problem then
    wyrd.notify("ai: " .. state.current .. ": " .. problem)
    return
  end

  state.selected = 1
  local header = state.current .. " / " .. p.model
  render(header, "thinking…\n\n" .. prompt, "q to close; the reply comes when it is ready")
  state.answer = nil
  wyrd.async(function()
    local text, err
    local key, why = key_of(p)
    local config
    if key == false then
      err = why
    else
      config, err = providers.request(p, messages, system, key)
    end
    if config then
      local result = wyrd.run({ "curl", "--config", "-" }, { stdin = config })
      if result.code ~= 0 then
        err = (result.stderr ~= "" and result.stderr or "curl failed"):gsub("%s+$", "")
      else
        text, err = providers.parse(p, result.stdout)
      end
    end
    if not state.window then return end -- closed while waiting
    if not text then
      state.answer = { text = "Error: " .. tostring(err), header = header }
      render(header, state.answer.text, "q to close")
      return
    end
    state.history[#state.history + 1] = { role = "user", content = content }
    state.history[#state.history + 1] = { role = "assistant", content = text }
    state.answer = { text = text, header = header }
    render(header, text, HINT)
  end)
end

--- Shows the last answer again.
function M.open()
  if not state.answer then
    wyrd.notify("ai: nothing asked yet; :ai <message>")
    return
  end
  render(state.answer.header, state.answer.text, HINT)
end

local function with_selection(prompt)
  return function()
    local text = selection_text()
    if not text then
      wyrd.notify("ai: select some text first")
      return
    end
    M.ask(prompt, "Selected text:\n```\n" .. text .. "\n```")
  end
end

local function model_command(args)
  args = args:gsub("^%s+", ""):gsub("%s+$", "")
  if args == "" then
    local names = {}
    for name, p in pairs(state.providers) do
      names[#names + 1] = (name == state.current and "* " or "") .. name .. " (" .. p.model .. ")"
    end
    table.sort(names)
    wyrd.notify("ai: " .. table.concat(names, ", "))
    return
  end
  local name, model = args:match("^([^/%s]+)/?(.*)$")
  local p = state.providers[name]
  if not p then
    wyrd.notify("ai: no provider " .. name)
    return
  end
  if model ~= "" then p.model = model end
  -- A conversation never follows you to another provider.
  if name ~= state.current then state.history, state.answer = {}, nil end
  state.current = name
  wyrd.notify("ai: " .. name .. " / " .. p.model)
end

local function models_command()
  local p = provider()
  wyrd.async(function()
    local key, why = key_of(p)
    if key == false then return wyrd.notify("ai: " .. why) end
    local config, err = providers.models_request(p, key)
    if not config then return wyrd.notify("ai: " .. err) end
    local result = wyrd.run({ "curl", "--config", "-" }, { stdin = config })
    local names
    if result.code == 0 then
      names, err = providers.parse_models(result.stdout)
    else
      err = result.stderr:gsub("%s+$", "")
    end
    if not names then return wyrd.notify("ai: " .. tostring(err)) end
    wyrd.notify("ai: " .. state.current .. " has " .. table.concat(names, ", "))
  end)
end

function M.setup(options)
  options = options or {}
  state.providers = {}
  for name, defaults in pairs(providers.defaults) do
    local copy = {}
    for k, v in pairs(defaults) do copy[k] = v end
    state.providers[name] = copy
  end
  for name, user in pairs(options.providers or {}) do
    local base = state.providers[name] or {}
    for k, v in pairs(user) do base[k] = v end
    state.providers[name] = base
  end
  state.current = options.default or state.current
  state.deny = {}
  for _, list in ipairs({ options.deny or {}, (options.completion or {}).deny or {} }) do
    for _, pattern in ipairs(list) do state.deny[#state.deny + 1] = pattern end
  end

  wyrd.commands.add("ai", function(args)
    local selected = selection_text()
    if selected then
      local ok, why = permit(wyrd.buffer.path())
      if not ok then return wyrd.notify("ai: " .. why) end
    end
    M.ask(args, selected and ("Selected text:\n```\n" .. selected .. "\n```") or nil)
  end)
  wyrd.commands.add("ai-file", function(args)
    local ok, why = permit(wyrd.buffer.path())
    if not ok then return wyrd.notify("ai: " .. why) end
    local text = wyrd.buffer.text()
    if #text > MAX_CONTEXT then text = text:sub(1, MAX_CONTEXT) .. "\n…(cut)" end
    M.ask(args, "The whole file:\n```\n" .. text .. "\n```")
  end)
  wyrd.commands.add("ai-new", M.new_chat)
  wyrd.commands.add("ai-model", model_command)
  wyrd.commands.add("ai-models", models_command)
  wyrd.commands.add("ai-show", M.open)
  if wyrd.ghost then
    local completion = options.completion or {}
    if completion.keys == nil then completion.keys = options.keys end
    local api = { provider = provider, key = key_of, permit = permit }
    require("ai.complete").setup(completion, api)
    require("ai.instruct").setup(completion, api)
  end

  if options.keys == false then return end
  local keys = {
    open = "<space>io",
    new = "<space>in",
    explain = "<space>ie",
    fix = "<space>ix",
    edit = "<space>ii",
  }
  for name, key in pairs(options.keys or {}) do keys[name] = key end
  wyrd.keymap.group("<space>i", "ai")
  wyrd.keymap.set("normal", keys.open, M.open, "ai: show the last answer")
  wyrd.keymap.set("normal", keys.new, M.new_chat, "ai: new conversation")
  wyrd.keymap.set("normal", keys.explain, with_selection("Explain this."), "ai: explain the selection")
  if wyrd.prompt then
    wyrd.keymap.set("normal", keys.edit, function() require("ai.instruct").start() end, "ai: edit the selection")
  end
  wyrd.keymap.set(
    "normal",
    keys.fix,
    with_selection("Fix any problem in this and give the corrected code."),
    "ai: fix the selection"
  )
end

return M
