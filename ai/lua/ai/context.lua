-- The pure parts of inline completion: what may be sent, what is sent, and what
-- comes back. Kept apart so they can be tested without Wyrd.
local M = {}

-- Files that are never sent, whatever the settings: keys, credentials and the like.
M.DENY = {
  "%.env", "%.pem$", "%.key$", "%.p12$", "%.pfx$", "%.kdbx$", "%.gpg$", "%.asc$",
  "id_rsa", "id_dsa", "id_ecdsa", "id_ed25519", "%.netrc", "%.npmrc", "%.pypirc",
  "secret", "credential", "password", "token", "%.aws[/\\]", "%.ssh[/\\]", "%.gnupg[/\\]",
}

--- Whether `path` may go to a provider: not matching the built-in deny list or the
--- user's `extra` patterns (Lua patterns, matched on the lowercase path).
function M.allowed(path, extra)
  if not path then return false end
  local lower = path:lower()
  for _, list in ipairs({ M.DENY, extra or {} }) do
    for _, pattern in ipairs(list) do
      if lower:find(pattern) then return false end
    end
  end
  return true
end

--- The byte offset after the first `chars` characters of `text`.
function M.byte_after(text, chars)
  local at = 0
  for _ = 1, chars do
    local nxt = text:find("[^\128-\191]", at + 2)
    if not nxt then return #text end
    at = nxt - 1
  end
  return at
end

--- Splits `text` at the cursor, `chars` characters in, keeping at most `before_max`
--- bytes before it and `after_max` after it, cut at character boundaries.
function M.split(text, chars, before_max, after_max)
  local at = M.byte_after(text, chars)
  local before, after = text:sub(1, at), text:sub(at + 1)
  if #before > before_max then
    local start = #before - before_max + 1
    while start <= #before and before:byte(start) >= 128 and before:byte(start) < 192 do
      start = start + 1
    end
    before = before:sub(start)
  end
  if #after > after_max then
    local stop = after_max
    while stop > 0 and after:byte(stop + 1) and after:byte(stop + 1) >= 128 and after:byte(stop + 1) < 192 do
      stop = stop - 1
    end
    after = after:sub(1, stop)
  end
  return before, after
end

--- Whether only blanks follow the cursor on its line, so a suggestion covers no text.
function M.at_line_end(after)
  return after:match("^[ \t]*\r?\n") ~= nil or after:match("^[ \t]*$") ~= nil
end

--- A model's reply as text to insert: no code fence around it, no marker repeated,
--- at most `max_lines` lines. Empty when it holds nothing.
function M.clean(reply, max_lines)
  local text = reply:gsub("\r", "")
  local fenced = text:match("^%s*```[^\n]*\n(.-)\n?```%s*$")
  if fenced then text = fenced end
  text = text:gsub("<CURSOR>", "")
  local lines, count = {}, 0
  for line in (text .. "\n"):gmatch("(.-)\n") do
    count = count + 1
    if count > max_lines then break end
    lines[#lines + 1] = line
  end
  return (table.concat(lines, "\n"):gsub("%s+$", ""))
end

return M
