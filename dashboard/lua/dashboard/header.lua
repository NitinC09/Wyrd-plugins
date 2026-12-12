-- The name in large letters: solid blocks in a gradient across the word, with
-- the drop shadow in the theme's quiet colour. Leaves room for a logo beside it.

local colors = require("dashboard.colors")
local ui = wyrd.ui

local M = {}

M.WYRD = {
  "██╗    ██╗██╗   ██╗██████╗ ██████╗ ",
  "██║    ██║╚██╗ ██╔╝██╔══██╗██╔══██╗",
  "██║ █╗ ██║ ╚████╔╝ ██████╔╝██║  ██║",
  "██║███╗██║  ╚██╔╝  ██╔══██╗██║  ██║",
  "╚███╔███╔╝   ██║   ██║  ██║██████╔╝",
  " ╚══╝╚══╝    ╚═╝   ╚═╝  ╚═╝╚═════╝ ",
}

local function chars(line)
  local out = {}
  for char in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    out[#out + 1] = char
  end
  return out
end

-- One row of the header as runs of the same style, so few nodes are drawn.
local function row(line, width)
  local runs, current, style = {}, {}, nil
  local function flush()
    if #current > 0 then
      runs[#runs + 1] = ui.text(table.concat(current), style)
    end
    current = {}
  end
  for column, char in ipairs(chars(line)) do
    local wanted
    if char == "█" then
      local band = math.floor((column - 1) / width * colors.BANDS) + 1
      wanted = "dashboard.header." .. math.min(band, colors.BANDS)
    else
      wanted = "dashboard.shadow"
    end
    if wanted ~= style then
      flush()
      style = wanted
    end
    current[#current + 1] = char
  end
  flush()
  return ui.row(runs)
end

-- `lines` as a header, or the name when none are given.
function M.node(lines)
  lines = lines or M.WYRD
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, #chars(line))
  end
  local rows = {}
  for _, line in ipairs(lines) do
    rows[#rows + 1] = row(line, width)
  end
  return ui.column(rows)
end

return M
