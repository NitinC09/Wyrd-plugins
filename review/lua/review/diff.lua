-- Reading `git diff` output into files and hunks, and rebuilding a patch for one hunk.
local M = {}

--- Splits unified diff text into files: `{ path, header = {lines}, hunks = {...} }`,
--- each hunk `{ head = "@@ ... @@ ...", lines = {...}, old = n, new = n, added, removed }`.
--- A file with no hunks (binary, mode change, rename) is kept with `hunks = {}`.
function M.parse(text)
  local files, file, hunk = {}, nil, nil
  for line in (text:gsub("\r?\n$", "") .. "\n"):gmatch("(.-)\r?\n") do
    local a, b = line:match("^diff %-%-git a/(.-) b/(.+)$")
    if a then
      file = { path = b, header = { line }, hunks = {} }
      files[#files + 1] = file
      hunk = nil
    elseif file and line:match("^@@ ") then
      local old, new = line:match("^@@ %-(%d+),?%d* %+(%d+)")
      hunk = { head = line, lines = {}, old = tonumber(old), new = tonumber(new), added = 0, removed = 0 }
      file.hunks[#file.hunks + 1] = hunk
    elseif hunk then
      local first = line:sub(1, 1)
      if first == "+" then
        hunk.added = hunk.added + 1
      elseif first == "-" then
        hunk.removed = hunk.removed + 1
      end
      hunk.lines[#hunk.lines + 1] = line
    elseif file then
      file.header[#file.header + 1] = line
      if line:match("^Binary files") or line:match("^GIT binary patch") then file.binary = true end
    end
  end
  return files
end

--- A patch that `git apply` accepts, holding only `hunk` of `file`.
function M.patch(file, hunk)
  local out = {}
  for _, l in ipairs(file.header) do out[#out + 1] = l end
  out[#out + 1] = hunk.head
  for _, l in ipairs(hunk.lines) do out[#out + 1] = l end
  return table.concat(out, "\n") .. "\n"
end

--- The total number of hunks.
function M.count(files)
  local n = 0
  for _, f in ipairs(files) do n = n + #f.hunks end
  return n
end

return M
