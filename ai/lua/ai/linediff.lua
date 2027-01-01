-- A line diff of two texts for showing a proposed change: pure, so it can be tested.
local M = {}

M.LIMIT = 1500 -- lines on each side; more is not compared

local function lines_of(text)
  local lines = {}
  if text == "" then return lines end
  for line in (text:gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
    lines[#lines + 1] = line
  end
  -- "a\n" is one line, not a line and an empty one.
  if #lines > 1 and lines[#lines] == "" then lines[#lines] = nil end
  return lines
end

--- The changes from `old` to `new` as `{ kind = "same"|"add"|"del", text }`, in order,
--- or nil when either side is longer than `LIMIT` lines.
function M.diff(old, new)
  local a, b = lines_of(old), lines_of(new)
  if #a > M.LIMIT or #b > M.LIMIT then return nil end
  -- Longest common subsequence, by dynamic programming from the end.
  local rows = {}
  for i = #a + 1, 1, -1 do
    rows[i] = {}
    for j = #b + 1, 1, -1 do
      if i > #a or j > #b then
        rows[i][j] = 0
      elseif a[i] == b[j] then
        rows[i][j] = rows[i + 1][j + 1] + 1
      else
        rows[i][j] = math.max(rows[i + 1][j], rows[i][j + 1])
      end
    end
  end
  local out, i, j = {}, 1, 1
  while i <= #a or j <= #b do
    if i <= #a and j <= #b and a[i] == b[j] then
      out[#out + 1] = { kind = "same", text = a[i] }
      i, j = i + 1, j + 1
    elseif i <= #a and (j > #b or rows[i + 1][j] >= rows[i][j + 1]) then
      out[#out + 1] = { kind = "del", text = a[i] }
      i = i + 1
    else
      out[#out + 1] = { kind = "add", text = b[j] }
      j = j + 1
    end
  end
  return out
end

--- How many lines were added and removed.
function M.counts(changes)
  local added, removed = 0, 0
  for _, change in ipairs(changes) do
    if change.kind == "add" then added = added + 1 elseif change.kind == "del" then removed = removed + 1 end
  end
  return added, removed
end

return M
