-- A small JSON encoder and decoder; LuaJIT has none built in.
local M = {}

local escapes = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }

local function quote(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    return escapes[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end

local function is_array(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n == #t
end

function M.encode(value)
  local kind = type(value)
  if kind == "string" then return quote(value) end
  if kind == "number" or kind == "boolean" then return tostring(value) end
  if value == nil or value == M.null then return "null" end
  if kind ~= "table" then error("cannot encode " .. kind) end
  local parts = {}
  if is_array(value) and next(value) ~= nil then
    for i, item in ipairs(value) do parts[i] = M.encode(item) end
    return "[" .. table.concat(parts, ",") .. "]"
  end
  local keys = {}
  for k in pairs(value) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  for _, k in ipairs(keys) do parts[#parts + 1] = quote(k) .. ":" .. M.encode(value[k]) end
  return "{" .. table.concat(parts, ",") .. "}"
end

M.null = setmetatable({}, { __tostring = function() return "null" end })

local function utf8_char(code)
  if code < 0x80 then return string.char(code) end
  if code < 0x800 then return string.char(0xC0 + math.floor(code / 64), 0x80 + code % 64) end
  if code < 0x10000 then
    return string.char(0xE0 + math.floor(code / 4096), 0x80 + math.floor(code / 64) % 64, 0x80 + code % 64)
  end
  return string.char(
    0xF0 + math.floor(code / 262144),
    0x80 + math.floor(code / 4096) % 64,
    0x80 + math.floor(code / 64) % 64,
    0x80 + code % 64
  )
end

local unescapes = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }

function M.decode(text)
  local pos = 1

  local function fail(why)
    error(string.format("bad JSON at %d: %s", pos, why), 0)
  end

  local function skip()
    pos = text:find("[^ \t\r\n]", pos) or #text + 1
  end

  local value

  local function string_value()
    pos = pos + 1
    local out = {}
    while true do
      local stop = text:find('["\\]', pos)
      if not stop then fail("unterminated string") end
      out[#out + 1] = text:sub(pos, stop - 1)
      if text:sub(stop, stop) == '"' then
        pos = stop + 1
        return table.concat(out)
      end
      local esc = text:sub(stop + 1, stop + 1)
      if esc == "u" then
        local code = tonumber(text:sub(stop + 2, stop + 5), 16)
        if not code then fail("bad \\u escape") end
        pos = stop + 6
        if code >= 0xD800 and code < 0xDC00 and text:sub(pos, pos + 1) == "\\u" then
          local low = tonumber(text:sub(pos + 2, pos + 5), 16)
          if low and low >= 0xDC00 and low < 0xE000 then
            code = 0x10000 + (code - 0xD800) * 1024 + (low - 0xDC00)
            pos = pos + 6
          end
        end
        out[#out + 1] = utf8_char(code)
      else
        local plain = unescapes[esc]
        if not plain then fail("bad escape") end
        out[#out + 1] = plain
        pos = stop + 2
      end
    end
  end

  function value()
    skip()
    local c = text:sub(pos, pos)
    if c == "{" then
      pos = pos + 1
      local object = {}
      skip()
      if text:sub(pos, pos) == "}" then
        pos = pos + 1
        return object
      end
      while true do
        skip()
        if text:sub(pos, pos) ~= '"' then fail("expected a key") end
        local key = string_value()
        skip()
        if text:sub(pos, pos) ~= ":" then fail("expected ':'") end
        pos = pos + 1
        object[key] = value()
        skip()
        local d = text:sub(pos, pos)
        pos = pos + 1
        if d == "}" then return object end
        if d ~= "," then fail("expected ',' or '}'") end
      end
    elseif c == "[" then
      pos = pos + 1
      local list = {}
      skip()
      if text:sub(pos, pos) == "]" then
        pos = pos + 1
        return list
      end
      while true do
        list[#list + 1] = value()
        skip()
        local d = text:sub(pos, pos)
        pos = pos + 1
        if d == "]" then return list end
        if d ~= "," then fail("expected ',' or ']'") end
      end
    elseif c == '"' then
      return string_value()
    end
    local literal = text:match("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
    if literal and literal ~= "" then
      pos = pos + #literal
      return tonumber(literal)
    end
    for word, result in pairs({ ["true"] = true, ["false"] = false }) do
      if text:sub(pos, pos + #word - 1) == word then
        pos = pos + #word
        return result
      end
    end
    if text:sub(pos, pos + 3) == "null" then
      pos = pos + 4
      return M.null
    end
    fail("unexpected " .. (c == "" and "end" or c))
  end

  local result = value()
  skip()
  if pos <= #text then fail("trailing text") end
  return result
end

return M
