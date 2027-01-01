-- A file explorer: a tree of the project's folders in a window at the side. It
-- only opens and browses; making, moving and deleting files is left to the shell.
local tree = require("explorer.tree")

local M = {}

local ui = wyrd.ui
local state

local function current()
  return state.rows[state.selected]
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
    return true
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
    state.tree = tree.new(root, wyrd.fs.list, state.tree.hidden)
    state.selected = 1
  end
end

local function keys()
  local map = {
    j = function() move(1) end,
    k = function() move(-1) end,
    ["<down>"] = function() move(1) end,
    ["<up>"] = function() move(-1) end,
    g = function() state.selected = 1 end,
    G = function() state.selected = #state.rows end,
    ["<C-d>"] = function() move(10) end,
    ["<C-u>"] = function() move(-10) end,
    ["<ret>"] = open_row,
    l = open_row,
    h = collapse_or_up,
    ["-"] = function() set_root(tree.parent(state.tree.root)) end,
    ["<bs>"] = function() set_root(tree.parent(state.tree.root)) end,
    ["="] = function()
      local row = current()
      if row and row.dir then
        set_root(row.path)
      end
    end,
    ["."] = function() state.tree.hidden = not state.tree.hidden end,
    r = function() tree.refresh(state.tree) end,
    q = M.close,
    ["<esc>"] = M.close,
  }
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

-- Opens the explorer on `root`, which defaults to the folder Wyrd is in.
function M.open(root)
  if state then
    return M.close()
  end
  root = root or wyrd.fs.cwd() or "."
  state = { tree = tree.new(root, wyrd.fs.list, M.hidden), selected = 1, rows = {} }
  state.options = {
    title = "Files",
    anchor = "top_right",
    width = M.width,
    height = "100%",
    keys = keys(),
  }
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
