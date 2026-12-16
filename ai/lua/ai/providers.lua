-- Turning a conversation into a curl request, and the reply back into text.
--
-- Two kinds cover everything: "openai" is the chat API that OpenAI, Ollama, LM Studio,
-- vLLM and most hosts and proxies speak, and "anthropic" is Claude's. The request is
-- handed to curl as a config on stdin, so a key never shows in the process list, and
-- keys are only ever read from the environment or a command, never stored.
local json = require("ai.json")

local M = {}

M.defaults = {
  ollama = { kind = "openai", url = "http://localhost:11434/v1", model = "llama3.2" },
  lmstudio = { kind = "openai", url = "http://localhost:1234/v1", model = "local-model" },
  vllm = { kind = "openai", url = "http://localhost:8000/v1", model = "local-model" },
  openai = { kind = "openai", url = "https://api.openai.com/v1", model = "gpt-4o-mini", key_env = "OPENAI_API_KEY" },
  anthropic = {
    kind = "anthropic",
    url = "https://api.anthropic.com/v1",
    model = "claude-sonnet-5-5",
    key_env = "ANTHROPIC_API_KEY",
  },
}

local function curl_quote(text)
  return '"' .. text:gsub('[\\"\n\r\t\v]', {
    ["\\"] = "\\\\",
    ['"'] = '\\"',
    ["\n"] = "\\n",
    ["\r"] = "\\r",
    ["\t"] = "\\t",
    ["\v"] = "\\v",
  }) .. '"'
end

local function is_local(url)
  local host = url:match("^http://%[?([^/:%]]+)")
  return host == "localhost" or host == "127.0.0.1" or host == "::1"
end

--- Checks a provider's settings; returns nil, or what is wrong.
function M.check(p)
  if p.kind ~= "openai" and p.kind ~= "anthropic" then
    return "kind must be \"openai\" or \"anthropic\""
  end
  if type(p.url) ~= "string" or not p.url:match("^https?://") then
    return "url must start with http:// or https://"
  end
  if type(p.model) ~= "string" or p.model == "" then return "no model set" end
  return nil
end

--- Cleans a key read from the environment or a command; nil if it cannot be one.
function M.clean_key(key)
  if type(key) ~= "string" then return nil end
  key = key:gsub("^%s+", ""):gsub("%s+$", "")
  if key == "" or key:find("[%c%s]") then return nil end
  return key
end

local function with_system(messages, system)
  local all = {}
  if system and system ~= "" then all[1] = { role = "system", content = system } end
  for _, m in ipairs(messages) do all[#all + 1] = m end
  return all
end

local function base(p)
  return (p.url:gsub("/+$", ""))
end

local function config(p, url, headers, body, key)
  local lines = {
    "silent",
    "show-error",
    "proto = \"=http,https\"",
    "max-time = " .. (tonumber(p.timeout) or 180),
    "url = " .. curl_quote(url),
  }
  if body then
    lines[#lines + 1] = 'request = "POST"'
    lines[#lines + 1] = 'header = "content-type: application/json"'
  end
  for _, header in ipairs(headers) do lines[#lines + 1] = "header = " .. curl_quote(header) end
  if body then lines[#lines + 1] = "data-raw = " .. curl_quote(json.encode(body)) end
  lines[#lines + 1] = 'write-out = "\\n%{http_code}"'
  return table.concat(lines, "\n") .. "\n"
end

local function auth(p, key)
  if p.kind == "anthropic" then
    return { "x-api-key: " .. (key or ""), "anthropic-version: 2023-06-01" }
  end
  return key and { "authorization: Bearer " .. key } or {}
end

--- The curl config for asking provider `p`. `messages` is a list of
--- `{ role = "user"|"assistant", content = string }`; `key` may be nil for a local
--- server. Returns the config, or nil and why not.
function M.request(p, messages, system, key)
  local problem = M.check(p)
  if problem then return nil, problem end
  if key and p.url:match("^http://") and not is_local(p.url) then
    return nil, "refusing to send a key over plain http to " .. p.url
  end
  if p.kind == "anthropic" then
    local body = { model = p.model, max_tokens = tonumber(p.max_tokens) or 4096, messages = messages }
    if system and system ~= "" then body.system = system end
    return config(p, base(p) .. "/messages", auth(p, key), body)
  end
  local body = { model = p.model, messages = with_system(messages, system) }
  return config(p, base(p) .. "/chat/completions", auth(p, key), body)
end

--- The curl config that lists the models a server offers.
function M.models_request(p, key)
  local problem = M.check(p)
  if problem then return nil, problem end
  if key and p.url:match("^http://") and not is_local(p.url) then
    return nil, "refusing to send a key over plain http to " .. p.url
  end
  return config(p, base(p) .. "/models", auth(p, key))
end

local function body_of(output)
  local body, status = output:match("^(.*)\n(%d+)%s*$")
  if not body then return nil, "no reply" end
  local ok, reply = pcall(json.decode, body)
  if not ok or type(reply) ~= "table" then
    return nil, "HTTP " .. status .. ": " .. body:sub(1, 200)
  end
  local failure = reply.error
  if failure and failure ~= json.null then
    return nil, tostring(type(failure) == "table" and failure.message or failure)
  end
  return reply, status
end

--- The text of a reply. `output` is curl's stdout: the body, a line break and the
--- HTTP status. Returns the text, or nil and what went wrong.
function M.parse(p, output)
  local reply, status = body_of(output)
  if not reply then return nil, status end
  local text
  if p.kind == "anthropic" then
    local parts = {}
    for _, block in ipairs(reply.content or {}) do
      if block.type == "text" then parts[#parts + 1] = block.text end
    end
    text = #parts > 0 and table.concat(parts) or nil
  else
    local choice = reply.choices and reply.choices[1]
    text = choice and choice.message and choice.message.content
  end
  if type(text) ~= "string" then return nil, "HTTP " .. status .. ": no text in the reply" end
  return text
end

--- The model names of a `models_request` reply.
function M.parse_models(output)
  local reply, status = body_of(output)
  if not reply then return nil, status end
  local names = {}
  for _, entry in ipairs(reply.data or {}) do
    if type(entry.id) == "string" then names[#names + 1] = entry.id end
  end
  table.sort(names)
  return names
end

return M
