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

return M
