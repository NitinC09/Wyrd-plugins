# ai

Ask AI models from inside Wyrd. Local servers (Ollama, LM Studio, vLLM) and hosted ones
(OpenAI, Anthropic, anything OpenAI-compatible) go through the same small code path.

Needs `curl` on the path. Wyrd's plugin API 1.

## Install

In Wyrd:

```text
:plugins add NitinC09/wyrd-plugins:ai
```

This installs it at the commit it is now and records that in `~/.config/wyrd/package.toml`.
Newer Wyrd versions also add `require("ai").setup({})` to your `init.lua` themselves
when that works; otherwise add it yourself as described under Setup.

## Setup

```lua
require("ai").setup({
  default = "ollama",
  providers = {
    ollama = { model = "qwen2.5-coder" },
    openai = { model = "gpt-4o-mini" },
    -- any other OpenAI-compatible server:
    work = { kind = "openai", url = "https://llm.example.com/v1", model = "x", key_cmd = { "pass", "show", "work-llm" } },
  },
})
```

Built in: `ollama` (`localhost:11434`), `lmstudio` (`:1234`), `vllm` (`:8000`), `openai`
and `anthropic`. Set only what differs.

## Keys

A key is never written into a config file, and the plugin never stores one.

- `key_env = "OPENAI_API_KEY"`: read from that environment variable. The hosted
  providers use `OPENAI_API_KEY` and `ANTHROPIC_API_KEY`. Wyrd must be started from a
  shell that has it set.
- `key_cmd = { "pass", "show", "name" }`: the output of a program, run without a shell,
  for a password manager or a keyring (`secret-tool`, `op read`, `security`).

Keys stay in memory and go to `curl` through its stdin, so they never show in the process
list. A key is refused over plain `http://` to anything but `localhost`, and a key with
spaces or line breaks is rejected. Local servers need none.

## Use

| Command | Action |
|---|---|
| `:ai <message>` | Ask; selected text goes along with the question |
| `:ai-file <message>` | Ask about the whole file (first 60 000 characters) |
| `:ai-new` | Start a fresh conversation |
| `:ai-model [provider[/model]]` | List providers, or switch to one and optionally a model |
| `:ai-models` | List what the current server offers |
| `:ai-show` | Show the last answer again |

In the answer window: `j`/`k` scroll, `r` replaces the selection with the first code block,
`i` inserts it, `n` starts a new conversation, `q` closes.

Keys, changeable with `setup({ keys = { ... } })` or off with `keys = false`:
`<space>io` last answer, `<space>in` new conversation, `<space>ie` explain the selection,
`<space>ix` fix the selection.

The conversation is kept in memory for the session only. Text of the file or selection is
sent to the provider you chose; pick a local one for code that must not leave the machine.

## Remove

```text
:plugins remove ai
```

Then take `require("ai")` out of your `init.lua`. Newer Wyrd versions comment it out
for you, and turn it back on if you add the plugin again. Restart Wyrd.

## Credits

By NitinC09, written with AI assistance. Talks to servers that speak the OpenAI chat API, which Ollama, LM Studio and vLLM all
offer, and to Anthropic's messages API, through `curl`. Nothing was copied from another
plugin; the window is built with Wyrd's own UI nodes, an idea Wyrd took from
[mochi.nvim](https://github.com/kawre/mochi.nvim).

Licensed under MPL-2.0, like the rest of this repository.
