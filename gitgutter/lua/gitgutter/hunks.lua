-- Turning `git diff -U0` output into signs: pure, so it can be tested without Wyrd.
local M = {}

M.ADDED = { text = "▍", style = "diff.plus" }
M.CHANGED = { text = "▍", style = "diff.delta" }
M.REMOVED = { text = "▔", style = "diff.minus" }

-- `@@ -a,b +c,d @@`: b and d default to 1 when left out.
local function counts(old, new)
  local a, b = old:match("^(%d+),?(%d*)$")
  local c, d = new:match("^(%d+),?(%d*)$")
  return tonumber(a), b == "" and 1 or tonumber(b), tonumber(c), d == "" and 1 or tonumber(d)
end

-- Signs `{ line, text, style }` for the hunks of a diff of the file against its old
-- version, as unified diff text with no context.
function M.signs(diff)
  local signs = {}
  for old, new in diff:gmatch("\n@@ %-(%S+) %+(%S+) @@") do
    local _, removed, start, added = counts(old, new)
    local kind
    if removed == 0 then
      kind = M.ADDED
    elseif added == 0 then
      kind = M.REMOVED
    else
      kind = M.CHANGED
    end
    if added == 0 then
      -- A removal sits on the line after the gap, or the first line at the top.
      signs[#signs + 1] = { line = math.max(start + 1, 1), text = kind.text, style = kind.style }
    else
      for line = start, start + added - 1 do
        signs[#signs + 1] = { line = line, text = kind.text, style = kind.style }
      end
    end
  end
  return signs
end

-- The first line of each run of marked lines, in order.
function M.starts(signs)
  local lines = {}
  for _, sign in ipairs(signs) do
    lines[#lines + 1] = sign.line
  end
  table.sort(lines)
  local starts = {}
  for i, line in ipairs(lines) do
    if i == 1 or line > lines[i - 1] + 1 then
      starts[#starts + 1] = line
    end
  end
  return starts
end

-- The change after `line`, or before it when `forward` is false; nil if none.
function M.step(starts, line, forward)
  if forward then
    for _, start in ipairs(starts) do
      if start > line then
        return start
      end
    end
  else
    for i = #starts, 1, -1 do
      if starts[i] < line then
        return starts[i]
      end
    end
  end
end

return M
