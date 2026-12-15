-- A start screen for Wyrd: the name, a line of greeting, actions with their
-- keys, and tiles for recent files, their projects and a project's activity.

local colors = require("dashboard.colors")
local git = require("dashboard.git")
local header = require("dashboard.header")
local recent = require("dashboard.recent")
local text = require("dashboard.text")
local ui = wyrd.ui

local M = {}

local WIDTH = 32 -- cells inside each list tile
local ROWS = 8 -- entries in each list tile
local WEEKS = 18 -- columns in the activity grid

local options = {
  header = nil,
  greeting = true,
  actions = nil,
}

local state = nil

local function config_file()
  local base = os.getenv("XDG_CONFIG_HOME")
    or (os.getenv("APPDATA") and os.getenv("APPDATA"))
    or ((os.getenv("HOME") or "") .. "/.config")
  return base .. "/wyrd/init.lua"
end

local function edit(path)
  M.close()
  wyrd.cmd("e " .. path)
end

local DEFAULT_ACTIONS = {
  { key = "f", label = "Files", run = function() wyrd.action("file_picker") end },
  { key = "r", label = "Recent", tile = "files" },
  { key = "p", label = "Projects", tile = "projects" },
  { key = "n", label = "New", run = function() M.close() end },
  { key = "t", label = "Theme", run = function() wyrd.cmd("theme") end },
  { key = "c", label = "Config", run = function() edit(config_file()) end },
  { key = "q", label = "Quit", run = function() wyrd.cmd("q") end },
}

local function span(s, style)
  return ui.text(s, style)
end

local function line(spans)
  return ui.row(spans)
end

-- `node` in the middle of the row it is in.
local function centered(node)
  return ui.row({ ui.spacer(), node, ui.spacer() })
end

-- What the dashboard shows that needs no git: recent files and the projects
-- they belong to, with git's details still to come.
local function gather()
  local files = recent.files()
  local projects, seen = {}, {}
  for _, file in ipairs(files) do
    local root = git.root(file.path)
    if root and not seen[root] and #projects < ROWS then
      seen[root] = true
      projects[#projects + 1] = {
        root = root,
        time = file.time,
        file = file.path,
        name = root:match("[^/\\]+$") or root,
        branch = "…",
        dirty = 0,
        ahead = 0,
      }
    end
  end
  local here = os.getenv("PWD") and git.root(os.getenv("PWD") .. "/.")
  return {
    files = files,
    projects = projects,
    repo = here or (projects[1] and projects[1].root),
    counts = {},
    total = 0,
  }
end

local render

-- Fills in what git says about `data`, redrawing as each answer comes, while
-- the dashboard shows the same data.
local function ask_git(data)
  local function still_shown()
    return state and state.data == data
  end
  for _, project in ipairs(data.projects) do
    local info = git.status(project.root)
    if not still_shown() then
      return
    end
    project.branch, project.dirty, project.ahead = info.branch, info.dirty, info.ahead
    render()
  end
  if data.repo then
    local counts, total = git.activity(data.repo, WEEKS * 7)
    if still_shown() then
      data.counts, data.total = counts, total
      render()
    end
  end
end

local function greeting()
  local hour = tonumber(os.date("%H"))
  local part = hour < 12 and "morning" or hour < 18 and "afternoon" or "evening"
  local user = os.getenv("USER") or os.getenv("USERNAME")
  local spans = {
    span("Good " .. part .. (user and ", " or ""), "dashboard.muted"),
    span(user or "", "dashboard.accent"),
    span("  ·  ", "dashboard.shadow"),
    span(os.date("%a %b %d"), "dashboard.muted"),
    span("  ·  ", "dashboard.shadow"),
    span("wyrd " .. wyrd.version, "dashboard.second"),
    span("  ·  ", "dashboard.shadow"),
    span(wyrd.theme.name(), "dashboard.muted"),
  }
  return centered(line(spans))
end

local function actions(width)
  local list = options.actions or DEFAULT_ACTIONS
  local wide = 0
  for _, action in ipairs(list) do
    wide = wide + text.width(action.label) + 7
  end
  local gap = wide <= width and "  " or " "
  local chips = {}
  for i, action in ipairs(list) do
    if i > 1 then
      chips[#chips + 1] = span(gap)
    end
    chips[#chips + 1] = span(" " .. action.label .. " ", "dashboard.chip")
    chips[#chips + 1] = span(" " .. action.key .. " ", "dashboard.key")
  end
  return centered(line(chips))
end

-- One entry of a list tile: a bar and highlight when selected and focused.
local function entry(spans, selected)
  local bar = span(selected and "▎" or " ", selected and "dashboard.bar" or nil)
  local row = { bar }
  for _, s in ipairs(spans) do
    row[#row + 1] = span(s[1], selected and "dashboard.selected" or s[2])
  end
  return line(row)
end

local function tile(title, count, rows, focused)
  local head = line({
    span(text.fit(title, WIDTH - 8), "dashboard.title"),
    span(text.fit(count, 8), "dashboard.muted"),
  })
  local body = { head }
  for _, row in ipairs(rows) do
    body[#body + 1] = row
  end
  for _ = #rows + 1, ROWS do
    body[#body + 1] = span(" ")
  end
  return ui.box(ui.column(body), {
    border = "rounded",
    border_style = focused and "dashboard.focus" or "dashboard.border",
    padding = { 0, 1 },
  })
end

local function files_tile()
  local rows, now = {}, os.time()
  for i = 1, math.min(ROWS, #state.data.files) do
    local file = state.data.files[i]
    local name = file.path:match("[^/\\]+$") or file.path
    local dir = text.home(file.path:sub(1, #file.path - #name - 1))
    local ago = " " .. text.ago(now - file.time)
    -- The bar takes a cell, and the time keeps a space before it.
    local room = WIDTH - 1 - #ago
    local shown = text.cut(name, room)
    local rest = text.fit(" " .. dir, room - text.width(shown))
    local selected = state.focus == "files" and state.selected.files == i
    rows[#rows + 1] = entry({ { shown, "ui.text" }, { rest, "dashboard.muted" }, { ago, "dashboard.shadow" } }, selected)
  end
  if #rows == 0 then
    rows[1] = span(text.fit(" Files you open show up here", WIDTH), "dashboard.muted")
  end
  return tile("Recent files", #state.data.files .. " files", rows, state.focus == "files")
end

local function projects_tile()
  local rows, now = {}, os.time()
  for i, project in ipairs(state.data.projects) do
    local marks = ""
    if project.dirty > 0 then
      marks = marks .. " ●" .. project.dirty
    end
    if project.ahead > 0 then
      marks = marks .. " ↑" .. project.ahead
    end
    local ago = text.ago(now - project.time)
    local name = text.cut(project.name, 14)
    local branch = text.fit(" " .. project.branch, WIDTH - 1 - text.width(name) - text.width(marks) - #ago - 1)
    local selected = state.focus == "projects" and state.selected.projects == i
    rows[#rows + 1] = entry({
      { name, "ui.text" },
      { branch, "dashboard.second" },
      { marks, "warning" },
      { " " .. ago, "dashboard.shadow" },
    }, selected)
  end
  if #rows == 0 then
    rows[1] = span(text.fit(" Git projects show up here", WIDTH), "dashboard.muted")
  end
  return tile("Projects", #state.data.projects .. " repos", rows, state.focus == "projects")
end

local function level(count)
  if not count or count == 0 then
    return 0
  elseif count <= 2 then
    return 1
  elseif count <= 5 then
    return 2
  elseif count <= 9 then
    return 3
  end
  return 4
end

local function activity_tile()
  local today = os.time()
  local weekday = tonumber(os.date("%w", today))
  local rows = {}
  for day = 0, 6 do
    local runs, current, style = {}, {}, nil
    for week = 0, WEEKS - 1 do
      local back = (WEEKS - 1 - week) * 7 + (weekday - day)
      local cell, wanted = "  ", nil
      if back >= 0 then
        local count = state.data.counts[os.date("%Y-%m-%d", today - back * 86400)]
        cell, wanted = "■ ", "dashboard.heat." .. level(count)
      end
      if wanted ~= style then
        if #current > 0 then
          runs[#runs + 1] = span(table.concat(current), style)
        end
        current, style = {}, wanted
      end
      current[#current + 1] = cell
    end
    runs[#runs + 1] = span(table.concat(current), style)
    rows[#rows + 1] = line(runs)
  end
  local name = state.data.repo and (state.data.repo:match("[^/\\]+$") or "") or "no project"
  local width = WEEKS * 2 - 1
  local total = state.data.total .. " commits"
  return ui.box(ui.column({
    line({
      span(text.fit("Activity · " .. name, width - #total), "dashboard.title"),
      span(total, "dashboard.second"),
    }),
    span(" "),
    ui.column(rows),
  }), { border = "rounded", border_style = "dashboard.border", padding = { 0, 1 } })
end

-- Outer widths, borders and padding included.
local LIST_TILE = WIDTH + 4
local ACTIVITY_TILE = WEEKS * 2 + 3

local function view()
  colors.apply()
  local width, height = ui.size()
  local body = {}
  local function add(node)
    body[#body + 1] = node
  end
  -- Short screens drop the blank rows between parts.
  local function gap()
    if height >= 28 then
      add(span(" "))
    end
  end
  add(ui.spacer())
  add(centered(header.node(options.header)))
  gap()
  if options.greeting then
    add(greeting())
  end
  gap()
  add(actions(width))
  gap()
  -- As many tiles as fit side by side, the activity grid first to go.
  local tiles = { files_tile() }
  if width >= 2 * LIST_TILE + 2 then
    tiles[#tiles + 1] = projects_tile()
  end
  if width >= 2 * LIST_TILE + ACTIVITY_TILE + 4 then
    tiles[#tiles + 1] = activity_tile()
  end
  add(centered(ui.row(tiles, 2)))
  add(ui.spacer())
  return ui.column(body)
end

local function list(name)
  return name == "files" and state.data.files or state.data.projects
end

local function move(delta)
  local count = math.min(ROWS, #list(state.focus))
  if count > 0 then
    state.selected[state.focus] = (state.selected[state.focus] - 1 + delta) % count + 1
  end
end

local function open_selected()
  local item = list(state.focus)[state.selected[state.focus]]
  if item then
    edit(item.file or item.path)
  end
end

function render()
  if state then
    ui.update(state.window, view(), state.options)
  end
end

local function keys()
  local map = {
    j = function() move(1) end,
    k = function() move(-1) end,
    ["<down>"] = function() move(1) end,
    ["<up>"] = function() move(-1) end,
    h = function() state.focus = "files" end,
    l = function() state.focus = "projects" end,
    ["<tab>"] = function() state.focus = state.focus == "files" and "projects" or "files" end,
    ["<ret>"] = open_selected,
    ["<esc>"] = function() M.close() end,
  }
  for _, action in ipairs(options.actions or DEFAULT_ACTIONS) do
    map[action.key] = function()
      if action.tile then
        state.focus = action.tile
      else
        action.run()
      end
    end
  end
  -- Redraw after each key, unless it closed the dashboard.
  for key, run in pairs(map) do
    map[key] = function()
      run()
      render()
    end
  end
  return map
end

function M.open()
  if state then
    return
  end
  state = { focus = "files", selected = { files = 1, projects = 1 }, data = gather() }
  state.options = {
    border = "none",
    padding = 0,
    width = "100%",
    height = "100%",
    style = "ui.background",
    keys = keys(),
  }
  state.window = ui.open(view(), state.options)
  -- In the background where Wyrd can; otherwise git runs now, before the first key.
  if git.background then
    wyrd.async(ask_git, state.data)
  else
    ask_git(state.data)
  end
end

function M.close()
  if state then
    ui.close(state.window)
    state = nil
  end
end

function M.toggle()
  if state then
    M.close()
  else
    M.open()
  end
end

-- `opts`: `header` (a list of lines to show instead of the name), `greeting`
-- (false to leave the greeting out), `actions` (a list of `{ key, label, run }`).
function M.setup(opts)
  for key, value in pairs(opts or {}) do
    options[key] = value
  end
  wyrd.events.on("open", function(path)
    recent.add(path)
    M.close()
  end)
  wyrd.events.on("save", function(path)
    recent.add(path)
  end)
  wyrd.events.on("mode", function(mode)
    if mode == "insert" then
      M.close()
    end
  end)
  wyrd.commands.add("dashboard", M.toggle)
  -- Fit and colour it again when the screen or theme changes; Wyrd 0.3 has
  -- neither event, so there it waits for the next key.
  for _, event in ipairs({ "resize", "theme" }) do
    pcall(wyrd.events.on, event, function()
      render()
    end)
  end
  -- Only for Wyrd started on its own, not on a file.
  if wyrd.buffer.path() == nil and wyrd.buffer.text() == "" then
    M.open()
  end
end

return M
