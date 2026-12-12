-- The dashboard's own scopes, worked out from whatever theme is shown: a
-- gradient between two of its colours for the header, shades of one for the
-- activity grid, and chips in its accent.

local M = {}

M.BANDS = 8
M.LEVELS = 4

local function rgb(color)
  local r, g, b = (color or ""):match("^#(%x%x)(%x%x)(%x%x)$")
  if r then
    return { tonumber(r, 16), tonumber(g, 16), tonumber(b, 16) }
  end
end

local function hex(c)
  return string.format("#%02x%02x%02x", c[1], c[2], c[3])
end

-- The colour `t` of the way from `a` to `b`.
local function mix(a, b, t)
  local out = {}
  for i = 1, 3 do
    out[i] = math.floor(a[i] + (b[i] - a[i]) * t + 0.5)
  end
  return out
end

local function fg(scope)
  local look = wyrd.theme.get(scope)
  return look and look.fg
end

local function bg(scope)
  local look = wyrd.theme.get(scope)
  return look and look.bg
end

local last = nil

-- Sets the dashboard's scopes for the current theme. Only a change reaches the
-- theme, since each one makes every client redraw in full.
function M.apply()
  local accent = fg("keyword") or fg("ui.linenr.selected") or "yellow"
  local second = fg("string") or fg("function") or accent
  local text = fg("ui.text") or "white"
  local back = bg("ui.background")
  local quiet = fg("ui.linenr") or fg("comment") or "gray"
  local chip = bg("ui.selection") or bg("ui.popup") or bg("ui.menu") or quiet
  local scopes = {
    ["dashboard.shadow"] = quiet,
    ["dashboard.muted"] = fg("comment") or quiet,
    ["dashboard.title"] = { fg = text, modifiers = { "bold" } },
    ["dashboard.accent"] = accent,
    ["dashboard.second"] = second,
    ["dashboard.border"] = quiet,
    ["dashboard.focus"] = accent,
    ["dashboard.chip"] = { fg = text, bg = chip },
    ["dashboard.key"] = { fg = back or "black", bg = accent, modifiers = { "bold" } },
    ["dashboard.selected"] = { fg = text, bg = chip },
    ["dashboard.bar"] = { fg = accent, bg = chip },
    ["dashboard.heat.0"] = bg("ui.selection") and { fg = bg("ui.selection") } or quiet,
  }
  local a, b = rgb(accent), rgb(second)
  for i = 1, M.BANDS do
    local t = (i - 1) / (M.BANDS - 1)
    scopes["dashboard.header." .. i] = (a and b) and hex(mix(b, a, t)) or (t < 0.5 and second or accent)
  end
  -- Shades fade toward the background, or toward black on a terminal's own.
  local floor = rgb(back) or { 0, 0, 0 }
  for level = 1, M.LEVELS do
    local t = 0.25 + 0.75 * (level / M.LEVELS)
    scopes["dashboard.heat." .. level] = b and hex(mix(floor, b, t)) or second
  end
  local key = {}
  for scope, look in pairs(scopes) do
    key[#key + 1] = scope .. "=" .. (type(look) == "table" and (tostring(look.fg) .. tostring(look.bg)) or look)
  end
  table.sort(key)
  key = table.concat(key, ";") .. wyrd.theme.name()
  if key ~= last then
    last = key
    wyrd.theme.extend(scopes)
  end
end

return M
