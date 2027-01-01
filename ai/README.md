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
`<space>ix` fix the selection, `<space>ii` edit the selection by instruction.

The conversation is kept in memory for the session only. Text of the file or selection is
sent to the provider you chose; pick a local one for code that must not leave the machine.

## Edit by instruction

Select the text to change (one selection), press `Space i i` or run `:ai-edit`, and type
what to change on the command line. The model's new version comes back as a diff in a
window: `a` or `Enter` takes it, `q` or `Esc` leaves the text alone, `j` `k` scroll. Nothing
is edited before that, a single `u` undoes it, and it is refused if the selection changed
while the model worked. `:ai-edit <instruction>` skips the prompt. Needs Wyrd 0.5.2.

## Files that are never sent

Nothing from a file goes to a provider (`:ai` with a selection, `:ai-file`, edits and
completion alike) when:

- the path matches the built-in deny list: `.env`, keys and certificates, `.ssh`,
  `.gnupg`, and names holding `secret`, `credential`, `password` or `token`, or your own
  Lua patterns in `deny = { "%.private/" }` (also accepted as `completion.deny`); or
- the project has a `.wyrd/init.lua` that is not trusted yet. Run `:trust` once you have
  read it.

## Inline completion

A suggestion appears dimmed after the cursor in insert mode once typing pauses. `Tab`
types it in, `Alt-]` asks for the next one (and `Alt-\` goes back; terminals cannot send `Alt-[`), any other key drops
it. Needs Wyrd 0.5.2 or later (it uses `wyrd.ghost`).

It is off. Text is only sent from a file once you turn completion on for it:

| Command | Action |
|---|---|
| `:ai-complete [on\|off]` | Turn completion on or off for the file being edited |

or for every file with `setup({ completion = { enable = true } })`. Files whose path
matches the built-in deny list (`.env`, keys and certificates, `.ssh`, and names holding
`secret`, `credential`, `password` or `token`) are never sent, and neither are files that
match your own Lua patterns in `completion.deny`. Up to 6 000 characters before the cursor
and 2 000 after go to the provider you chose, so pick a local one for code that must stay
on the machine.

```lua
require("ai").setup({
  completion = {
    enable = false,         -- true: every file, except the deny list
    delay = 400,            -- milliseconds of quiet before asking
    lines = 12,             -- the most lines of a suggestion
    deny = { "%.private/" },
    keys = { next = "<A-]>", prev = "<A-\\>" },  -- or keys = false
  },
})
```

A suggestion is asked for only when the cursor is at the end of a line, with nothing but
blanks after it, and the request is dropped the moment the text changes again. Only the
first line is drawn (with a mark when there are more), and `Tab` types all of it.

## Remove

```text
:plugins remove ai
```

Then take `require("ai")` out of your `init.lua`. Newer Wyrd versions comment it out
for you, and turn it back on if you add the plugin again. Restart Wyrd.
