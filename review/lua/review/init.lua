-- Review what an AI agent (or anything else) changed, hunk by hunk. The changes are
-- the unstaged ones in the git repository: accepting a hunk stages it, rejecting a
-- hunk takes it out of the file again, and what is left is what has not been
-- looked at yet. Nothing is ever committed.
local diff = require("review.diff")

local M = {}

local state = {
  root = nil,
  items = {}, -- every hunk, in order: { file, hunk, number, of }
  index = 1,
  scroll = 0,
  window = nil,
  confirm = nil, -- the hunk a first "x" is waiting to confirm
  undo = {}, -- patches of rejected hunks, newest last
  accepted = 0,
  rejected = 0,
  untracked = 0,
  busy = false,
  keys = nil,
}

local MAX_UNDO = 50

local function git(args, stdin)
  local command = { "git", "-c", "core.quotepath=off", "-C", state.root }
  for _, a in ipairs(args) do command[#command + 1] = a end
  return wyrd.run(command, { stdin = stdin })
end

local function close()
  if state.window then
    wyrd.ui.close(state.window)
    state.window = nil
  end
end

local function clip(line, width)
  line = line:gsub("\t", "    ")
  if #line > width then return line:sub(1, width - 1) .. "…" end
  return line
end

local function style_of(line)
  local first = line:sub(1, 1)
  if first == "+" then return "diff.plus" end
  if first == "-" then return "diff.minus" end
  if first == "\\" then return "dim" end
  return "normal"
end

local function show(content)
  local options = { title = "review", width = "90%", dim = true, keys = state.keys }
  if state.window and wyrd.ui.update(state.window, content, options) then return end
  state.window = wyrd.ui.open(content, options)
end

local function render(hint)
  local item = state.items[state.index]
  if not item then
    return show(wyrd.ui.column({
      wyrd.ui.text(string.format("Nothing left to review: %d accepted, %d rejected.", state.accepted, state.rejected), "accent"),
      wyrd.ui.text("u undo a rejection  r read the changes again  q close", "dim"),
    }))
  end
  local columns, rows = wyrd.ui.size()
  local width = math.max(40, math.floor(columns * 0.9) - 4)
  local height = math.max(6, math.floor(rows * 0.85) - 6)

  local file, hunk = item.file, item.hunk
  state.scroll = math.max(0, math.min(state.scroll, #hunk.lines - height))
  local body = {}
  for i = state.scroll + 1, math.min(#hunk.lines, state.scroll + height) do
    local line = hunk.lines[i]
    body[#body + 1] = wyrd.ui.text(clip(line == "" and " " or line, width), style_of(line))
  end
  for _ = #body + 1, height do body[#body + 1] = wyrd.ui.text(" ") end

  local title = string.format(
    "%d/%d  %s  hunk %d/%d  +%d -%d",
    state.index,
    #state.items,
    file.path,
    item.number,
    item.of,
    hunk.added,
    hunk.removed
  )
  local more = #hunk.lines > height and string.format("  (%d-%d of %d lines)", state.scroll + 1, math.min(#hunk.lines, state.scroll + height), #hunk.lines) or ""
  local status = string.format("accepted %d  rejected %d", state.accepted, state.rejected)
  if state.untracked > 0 then
    status = status .. string.format("  %d new file%s not shown", state.untracked, state.untracked == 1 and "" or "s")
  end
  local content = wyrd.ui.column({
    wyrd.ui.text(clip(title .. more, width), "accent"),
    wyrd.ui.text(clip(hunk.head, width), "diff.delta"),
    wyrd.ui.column(body),
    wyrd.ui.text(clip(status, width), "dim"),
    wyrd.ui.text(clip(hint or "n/p hunk  f/F file  a accept  A accept file  x reject  u undo  o open  q close", width), hint and "warning" or "dim"),
  })
  show(content)
end

local function load()
  local result = git({ "diff", "--no-color", "--no-ext-diff", "--no-renames", "-U3" })
  if result.code ~= 0 then return nil, (result.stderr:gsub("%s+$", "")) end
  local files = diff.parse(result.stdout)
  local items = {}
  for _, file in ipairs(files) do
    for i, hunk in ipairs(file.hunks) do
      items[#items + 1] = { file = file, hunk = hunk, number = i, of = #file.hunks }
    end
  end
  local others = git({ "ls-files", "--others", "--exclude-standard" })
  local untracked = 0
  if others.code == 0 then
    for _ in others.stdout:gmatch("[^\n]+") do untracked = untracked + 1 end
  end
  return items, untracked
end

--- Reads the changes again, keeping the place in the list.
local function refresh(keep)
  local items, extra = load()
  if not items then
    close()
    return wyrd.notify("review: " .. tostring(extra))
  end
  state.items = items
  state.untracked = extra
  state.confirm = nil
  state.index = math.max(1, math.min(keep or state.index, #items))
  state.scroll = 0
  render()
end

-- Runs `fn` as a step that cannot overlap another, then reads the changes again.
local function step(fn)
  return function()
    if state.busy then return end
    state.busy = true
    wyrd.async(function()
      local ok, err = pcall(fn)
      state.busy = false
      if not ok then wyrd.notify("review: " .. tostring(err)) end
    end)
  end
end

local function fail(result, what)
  local why = (result.stderr or ""):gsub("%s+$", "")
  wyrd.notify(string.format("review: could not %s: %s", what, why ~= "" and why or "git failed"))
end

local function accept()
  local item = state.items[state.index]
  if not item then return end
  local result = git({ "apply", "--cached", "--whitespace=nowarn", "-" }, diff.patch(item.file, item.hunk))
  if result.code ~= 0 then return fail(result, "accept") end
  state.accepted = state.accepted + 1
  refresh()
end

local function accept_file()
  local item = state.items[state.index]
  if not item then return end
  local count = 0
  for _, other in ipairs(state.items) do
    if other.file == item.file then count = count + 1 end
  end
  local result = git({ "add", "--", item.file.path })
  if result.code ~= 0 then return fail(result, "accept the file") end
  state.accepted = state.accepted + count
  refresh()
end

local function reject()
  local item = state.items[state.index]
  if not item then return end
  local patch = diff.patch(item.file, item.hunk)
  if state.confirm ~= item.hunk then
    state.confirm = item.hunk
    return render("x again discards this hunk from " .. item.file.path .. " (u brings it back); any other key cancels")
  end
  local result = git({ "apply", "-R", "--whitespace=nowarn", "-" }, patch)
  if result.code ~= 0 then return fail(result, "reject") end
  state.undo[#state.undo + 1] = patch
  if #state.undo > MAX_UNDO then table.remove(state.undo, 1) end
  state.rejected = state.rejected + 1
  wyrd.notify("review: rejected a hunk of " .. item.file.path .. "; if it is open in Wyrd, close that buffer and open it again")
  refresh()
end

local function undo()
  local patch = table.remove(state.undo)
  if not patch then return wyrd.notify("review: nothing to undo") end
  local result = git({ "apply", "--whitespace=nowarn", "-" }, patch)
  if result.code ~= 0 then
    state.undo[#state.undo + 1] = patch
    return fail(result, "undo")
  end
  state.rejected = math.max(0, state.rejected - 1)
  refresh()
end

-- Keys that only move are plain functions; those that run git go through `step`.
local function move(by)
  return function()
    state.confirm = nil
    if #state.items == 0 then return end
    state.index = (state.index - 1 + by) % #state.items + 1
    state.scroll = 0
    render()
  end
end

local function move_file(by)
  return function()
    state.confirm = nil
    local n = #state.items
    if n == 0 then return end
    local start = state.items[state.index].file
    local i = state.index
    for _ = 1, n do
      i = (i - 1 + by) % n + 1
      if state.items[i].file ~= start then
        -- Land on the first hunk of that file.
        local file = state.items[i].file
        while i > 1 and state.items[i - 1].file == file do i = i - 1 end
        state.index = i
        state.scroll = 0
        return render()
      end
    end
  end
end

local function scroll(by)
  return function()
    state.confirm = nil
    state.scroll = math.max(0, state.scroll + by)
    render()
  end
end

local function open_file()
  state.confirm = nil
  local item = state.items[state.index]
  if not item then return end
  local path = state.root .. "/" .. item.file.path
  close()
  wyrd.cmd("open " .. path)
  wyrd.notify(string.format("review: %s, hunk starts at line %d", item.file.path, item.hunk.new or 1))
end

local function quit()
  state.confirm = nil
  close()
end

--- Starts a review of the unstaged changes of the repository holding the current file
--- (or Wyrd's working folder).
function M.open()
  if state.busy then return end
  state.busy = true
  wyrd.async(function()
    local path = wyrd.buffer.path()
    local cwd = path and path:match("^(.*)[/\\]") or nil
    local top = wyrd.run({ "git", "rev-parse", "--show-toplevel" }, { cwd = cwd })
    if top.code ~= 0 then
      state.busy = false
      return wyrd.notify("review: not in a git repository")
    end
    local root = top.stdout:gsub("%s+$", "")
    -- Rejections stay undoable across reviews of the same repository.
    if root ~= state.root then state.accepted, state.rejected, state.undo = 0, 0, {} end
    state.root = root
    state.index = 1
    local ok, err = pcall(refresh, 1)
    state.busy = false
    if not ok then wyrd.notify("review: " .. tostring(err)) end
  end)
end

state.keys = {
  n = move(1),
  p = move(-1),
  ["<tab>"] = move(1),
  f = move_file(1),
  F = move_file(-1),
  j = scroll(1),
  k = scroll(-1),
  ["<down>"] = scroll(1),
  ["<up>"] = scroll(-1),
  ["<C-d>"] = scroll(10),
  ["<C-u>"] = scroll(-10),
  a = step(function()
    state.confirm = nil
    accept()
  end),
  A = step(function()
    state.confirm = nil
    accept_file()
  end),
  x = step(reject),
  u = step(function()
    state.confirm = nil
    undo()
  end),
  r = step(function()
    state.confirm = nil
    refresh()
  end),
  o = open_file,
  q = quit,
  ["<esc>"] = quit,
}

function M.setup(options)
  options = options or {}
  wyrd.commands.add("review", function() M.open() end)
  if options.keys == false then return end
  local keys = { open = "<space>gr" }
  for name, key in pairs(options.keys or {}) do keys[name] = key end
  wyrd.keymap.set("normal", keys.open, M.open, "review: changes by hunk")
end

return M
