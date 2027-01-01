-- A file explorer: a tree of the project's folders in a window at the side, for
-- browsing, opening, and making, renaming and deleting files.
local tree = require("explorer.tree")

local M = {}

local ui = wyrd.ui
local state

local windows = package.config:sub(1, 1) == "\\"

local function current()
  return state.rows[state.selected]
end

-- A word for the shell that cannot be read as anything but text.
local function quote(text)
  if windows then
    return '"' .. text:gsub('[%%"]', "") .. '"'
  end
  return "'" .. text:gsub("'", "'\\''") .. "'"
end

-- Which of `names` in `dir` git ignores. Outside a repository none are.
local function ignored(dir, names)
  local list = os.tmpname()
  local file = io.open(list, "wb")
  if not file then
    return {}
  end
  file:write(table.concat(names, "\0"), "\0")
  file:close()
  local pipe = io.popen("git -C " .. quote(dir) .. " check-ignore -z --stdin < " .. quote(list) .. " 2>" .. (windows and "nul" or "/dev/null"), "r")
  local set = {}
  if pipe then
    for name in (pipe:read("*a") or ""):gmatch("([^%z]+)") do
      set[name] = true
    end
    pipe:close()
  end
  os.remove(list)
  return set
end

local function render()
  state.rows = tree.rows(state.tree)
  state.selected = math.max(1, math.min(state.selected, #state.rows))
  local items = {}
  for i, row in ipairs(state.rows) do
    items[i] = tree.label(row)
  end
  local header = state.tree.root:gsub("^" .. (os.getenv("HOME") or "\0"):gsub("%p", "%%%0"), "~")
  local body = { ui.text(header, "title") }
  local why = tree.error(state.tree)
  if why then
    body[#body + 1] = ui.text(why, "error")
  elseif #items == 0 then
    body[#body + 1] = ui.text("empty", "dim")
  else
    body[#body + 1] = ui.list(items, state.selected)
  end
  if state.ask then
    body[#body + 1] = ui.text(state.ask.label, "dim")
    if state.ask.confirm then
      body[#body + 1] = ui.text("y / n", "warning")
    else
      body[#body + 1] = ui.input(state.ask.text)
    end
  elseif state.note then
    body[#body + 1] = ui.text(state.note, "warning")
  end
  ui.update(state.window, ui.column(body), state.options)
end

function M.close()
  if state then
    ui.close(state.window)
    state = nil
  end
end

local function move(by)
  state.selected = math.max(1, math.min(state.selected + by, #state.rows))
end

local function open_row()
  local row = current()
  if not row then
    return
  end
  if row.dir then
    tree.toggle(state.tree, row)
  else
    local path = row.path
    M.close()
    wyrd.cmd("e " .. path)
  end
end

local function collapse_or_up()
  local row = current()
  if row and row.dir and row.open then
    tree.toggle(state.tree, row)
    return
  end
  -- Otherwise go to the folder the row is in.
  local parent = row and tree.parent(row.path)
  for i, other in ipairs(state.rows) do
    if other.path == parent then
      state.selected = i
      return
    end
  end
end

local function set_root(root)
  if root then
    state.tree = tree.new(root, wyrd.fs.list, state.tree.hidden, ignored)
    state.selected = 1
  end
end

-- The folder new files go in: the selected folder when open, else the one the row is in.
local function target_dir()
  local row = current()
  if not row then
    return state.tree.root
  end
  if row.dir and row.open then
    return row.path
  end
  return tree.parent(row.path) or state.tree.root
end

local function exists(path)
  local file = io.open(path, "rb")
  if file then
    file:close()
    return true
  end
  return false
end

local function make_dir(path)
  local command = windows and ("mkdir " .. quote((path:gsub("/", "\\"))) .. " >nul 2>&1")
    or ("mkdir -p " .. quote(path) .. " >/dev/null 2>&1")
  local ok = os.execute(command)
  return ok == true or ok == 0
end

local function create(name)
  if name == "" then
    return
  end
  local folder = name:sub(-1) == "/"
  local path = tree.join(target_dir(), (name:gsub("/+$", "")))
  if exists(path) then
    state.note = "already exists: " .. name
    return
  end
  local ok
  if folder then
    ok = make_dir(path)
  else
    local parent = tree.parent(path)
    if parent and not exists(parent) then
      make_dir(parent)
    end
    local file = io.open(path, "wb")
    ok = file ~= nil
    if file then
      file:close()
    end
  end
  state.note = nil
  if not ok then
    state.note = "cannot create " .. name
  end
  tree.refresh(state.tree)
end

local function rename(name)
  local row = current()
  if not row or name == "" or name == row.name then
    return
  end
  if name:find("[/\\]") then
    state.note = "a name cannot hold a slash"
    return
  end
  local path = tree.join(tree.parent(row.path) or state.tree.root, name)
  if exists(path) then
    state.note = "already exists: " .. name
    return
  end
  local ok, why = os.rename(row.path, path)
  state.note = nil
  if not ok then
    state.note = tostring(why)
  end
  tree.refresh(state.tree)
end

local function delete()
  local row = current()
  if not row then
    return
  end
  -- Only files and empty folders go; a folder with things in it is left alone.
  local ok = os.remove(row.path)
  state.note = nil
  if not ok then
    state.note = row.dir and "the folder is not empty" or ("cannot delete " .. row.name)
  end
  tree.refresh(state.tree)
end

-- Asks for a line of text, or for y or n, then calls `done`.
local function ask(label, text, done, confirm)
  state.ask = { label = label, text = text or "", done = done, confirm = confirm }
  state.note = nil
end

local function answer(accept)
  local asked = state.ask
  state.ask = nil
  if accept then
    asked.done(asked.text)
  end
end

-- While asking, printable keys go to the answer instead of moving.
local function typed(char, normal)
  return function()
    if not state.ask then
      return normal()
    end
    if state.ask.confirm then
      if char == "y" then
        answer(true)
      elseif char == "n" then
        answer(false)
      end
    else
      state.ask.text = state.ask.text .. char
    end
  end
end

local function keys()
  local actions = {
    j = function() move(1) end,
    k = function() move(-1) end,
    g = function() state.selected = 1 end,
    G = function() state.selected = #state.rows end,
    l = open_row,
    h = collapse_or_up,
    ["-"] = function() set_root(tree.parent(state.tree.root)) end,
    ["="] = function()
      local row = current()
      if row and row.dir then
        set_root(row.path)
      end
    end,
    ["."] = function() state.tree.hidden = not state.tree.hidden end,
    i = function() state.tree.ignored = not state.tree.ignored end,
    r = function()
      local row = current()
      if row then
        ask("rename to:", row.name, rename)
      end
    end,
    a = function() ask("new file (end with / for a folder):", "", create) end,
    d = function()
      local row = current()
      if row then
        ask("delete " .. row.name .. (row.dir and "/" or "") .. "?", "", delete, true)
      end
    end,
    R = function() tree.refresh(state.tree) end,
    q = M.close,
  }
  local map = {}
  -- Every printable key, so an answer can hold any of them.
  for code = 32, 126 do
    local char = string.char(code)
    local name = char == " " and "<space>" or char == "<" and "<lt>" or char
    map[name] = typed(char, actions[char] or function() end)
  end
  local function plain(key, normal)
    map[key] = function()
      if state.ask then
        return
      end
      normal()
    end
  end
  map["<down>"] = function() if not state.ask then move(1) end end
  map["<up>"] = function() if not state.ask then move(-1) end end
  plain("<C-d>", function() move(10) end)
  plain("<C-u>", function() move(-10) end)
  map["<ret>"] = function()
    if not state.ask then
      return open_row()
    end
    if not state.ask.confirm then
      answer(true)
    end
  end
  map["<bs>"] = function()
    if state.ask then
      state.ask.text = state.ask.text:gsub("[\128-\191]*.$", "")
    else
      set_root(tree.parent(state.tree.root))
    end
  end
  map["<esc>"] = function()
    if state.ask then
      answer(false)
    else
      M.close()
    end
  end
  -- Redraw after each key, unless it closed the window.
  for key, run in pairs(map) do
    map[key] = function()
      run()
      if state then
        render()
      end
    end
  end
  return map
end

-- Opens the explorer on `root`, which defaults to the folder Wyrd is in, with the
-- file being edited selected when it is under it.
function M.open(root)
  if state then
    return M.close()
  end
  root = root or wyrd.fs.cwd() or "."
  state = { tree = tree.new(root, wyrd.fs.list, M.hidden, ignored), selected = 1, rows = {} }
  state.options = {
    title = "Files",
    anchor = "top_right",
    width = M.width,
    height = "100%",
    keys = keys(),
  }
  local path = wyrd.buffer.path()
  local found = path and tree.reveal(state.tree, path)
  if found then
    state.selected = found
  end
  state.window = ui.open(ui.text(""), state.options)
  render()
end

-- Opens it on the folder of the file being edited.
function M.open_here()
  local path = wyrd.buffer.path()
  M.open(path and tree.parent(path) or nil)
end

function M.setup(options)
  options = options or {}
  if not wyrd.fs then
    wyrd.notify("explorer needs a newer Wyrd (wyrd.fs is missing)")
    return
  end
  M.width = options.width or 36
  M.hidden = options.hidden or false
  wyrd.commands.add("explorer", function() M.open() end)
  if options.keys == false then
    return
  end
  local keys = { open = "<space>e", here = "<space>E" }
  for name, key in pairs(options.keys or {}) do
    keys[name] = key
  end
  wyrd.keymap.set("normal", keys.open, function() M.open() end, "explorer: project folder")
  wyrd.keymap.set("normal", keys.here, M.open_here, "explorer: folder of this file")
end

return M
