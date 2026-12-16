package.path = "../lua/?.lua;../lua/?/init.lua;" .. package.path
local json = require("ai.json")
local providers = require("ai.providers")
local d = providers.defaults

local function eq(a, b, what)
  if a ~= b then error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2) end
end

local sample = { a = { 1, 2, { b = "x\ny\"z\\" } }, ["é"] = "日本\u{1F600}", n = 1.5, t = true, f = false }
local back = json.decode(json.encode(sample))
eq(back.a[3].b, 'x\ny"z\\', "string escapes")
eq(back["é"], "日本\u{1F600}", "unicode")
eq(back.n, 1.5, "number")
eq(back.f, false, "false")
eq(json.decode('"\\ud83d\\ude00"'), "\u{1F600}", "surrogate pair")
eq(json.encode({}), "{}", "empty table is an object")
eq(json.encode({ "a", "b" }), '["a","b"]', "array")
eq(select(2, pcall(json.decode, "{")):match("bad JSON") ~= nil, true, "bad JSON is an error")

local msg = { { role = "user", content = 'say "hi"\n' } }

-- The key goes in the curl config only; the body stays on one line, escaped twice.
local request = providers.request(d.anthropic, msg, "be brief", "sk-secret")
assert(request:find('header = "x%-api%-key: sk%-secret"'), request)
assert(request:find("/v1/messages", 1, true), request)
assert(request:find('say \\\\\\"hi\\\\\\"', 1, true), "quotes escaped for JSON, then curl")
assert(select(2, request:gsub("\n", "")) == 11, "one line per setting")

-- One path serves every local server, with no key.
for _, name in ipairs({ "ollama", "lmstudio", "vllm" }) do
  local r = providers.request(d[name], msg, nil, nil)
  assert(r:find("/chat/completions", 1, true) and not r:find("authorization", 1, true), name)
end
assert(providers.request(d.openai, msg, nil, "k"):find("authorization: Bearer k", 1, true))

-- A key is never sent in the clear to another machine.
local remote = { kind = "openai", url = "http://example.com/v1", model = "m" }
local none, why = providers.request(remote, msg, nil, "k")
eq(none, nil, "plain http with a key")
assert(why:find("refusing"), why)
assert(providers.request({ kind = "openai", url = "http://127.0.0.1:8000/v1", model = "m" }, msg, nil, "k"))
assert(providers.request(remote, msg, nil, nil), "no key is fine over http")

-- Bad settings are named.
assert(providers.check({ kind = "x", url = "http://a", model = "m" }):find("kind"))
assert(providers.check({ kind = "openai", url = "file:///etc", model = "m" }):find("url"))
assert(providers.check({ kind = "openai", url = "http://a" }):find("model"))

-- Keys.
eq(providers.clean_key("  sk-abc\n"), "sk-abc", "trimmed")
eq(providers.clean_key("a b"), nil, "spaces")
eq(providers.clean_key("a\nheader = x"), nil, "newline")
eq(providers.clean_key(""), nil, "empty")

-- Replies.
eq(providers.parse(d.openai, '{"choices":[{"message":{"content":"hi"}}]}\n200'), "hi", "openai")
eq(providers.parse(d.anthropic, '{"content":[{"type":"text","text":"a"},{"type":"text","text":"b"}]}\n200'), "ab", "anthropic")
local text, err = providers.parse(d.openai, '{"error":{"message":"bad key"}}\n401')
eq(text, nil, "error reply")
eq(err, "bad key", "error message")
assert(select(2, providers.parse(d.openai, "<html>nope</html>\n502")):find("HTTP 502"))
local names = providers.parse_models('{"data":[{"id":"b"},{"id":"a"}]}\n200')
eq(table.concat(names, ","), "a,b", "models")
print("ok")
