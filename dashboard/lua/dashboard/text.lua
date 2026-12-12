-- Measuring and fitting text in cells. LuaJIT has no utf8 library, so code
-- points are counted by their lead bytes; each is taken as one cell wide.

local M = {}

function M.width(s)
  local _, count = s:gsub("[^\128-\191]", "")
  return count
end

-- `s` cut to `width` cells, ending in an ellipsis when it was longer.
function M.cut(s, width)
  if M.width(s) <= width then
    return s
  end
  local out, used = {}, 0
  for char in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if used + 1 >= width then
      break
    end
    out[#out + 1] = char
    used = used + 1
  end
  return table.concat(out) .. "…"
end

-- `s` cut or padded with spaces to exactly `width` cells.
function M.fit(s, width)
  s = M.cut(s, width)
  return s .. string.rep(" ", width - M.width(s))
end

-- "2m", "3h", "4d" or "5w" for a time `seconds` ago.
function M.ago(seconds)
  if seconds < 3600 then
    return math.max(1, math.floor(seconds / 60)) .. "m"
  elseif seconds < 86400 then
    return math.floor(seconds / 3600) .. "h"
  elseif seconds < 86400 * 14 then
    return math.floor(seconds / 86400) .. "d"
  end
  return math.floor(seconds / (86400 * 7)) .. "w"
end

-- `path` with the home folder written as `~`.
function M.home(path)
  local home = os.getenv("HOME") or os.getenv("USERPROFILE")
  if home and path:sub(1, #home) == home then
    return "~" .. path:sub(#home + 1)
  end
  return path
end

return M
