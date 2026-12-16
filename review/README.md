# review

Go through the changes an AI agent made, one hunk at a time, and keep or throw away each
one. It works on the unstaged changes of the git repository, so it suits any tool that
edits files in place (Claude Code, aider, a local agent script).

Needs `git` on the path. Wyrd's plugin API 1.

## Install

In Wyrd:

```text
:plugins add NitinC09/wyrd-plugins:review
```

This installs it at the commit it is now and records that in `~/.config/wyrd/package.toml`.
Newer Wyrd versions also add `require("review").setup({})` to your `init.lua` themselves
when that works; otherwise add it yourself as described under Setup.

## Setup

```lua
require("review").setup({})   -- adds :review and <space>gr
```

`setup({ keys = { open = "<space>gr" } })` changes the key, `keys = false` leaves it off.

## Use

`:review` opens a window with the first hunk, its file, and how many are left.

| Key | Action |
|---|---|
| `n` `p` (or `Tab`) | Next, previous hunk |
| `f` `F` | First hunk of the next, previous file |
| `j` `k`, `Ctrl-d` `Ctrl-u` | Scroll a long hunk |
| `a` | Accept: stage the hunk |
| `A` | Accept the whole file |
| `x`, then `x` again | Reject: take the hunk out of the file |
| `u` | Undo the last rejections, newest first |
| `r` | Read the changes again |
| `o` | Open the file |
| `q` | Close |

Accepting only stages, and nothing is committed. Because staged hunks leave the list, what
is shown is always what has not been looked at yet, and `git diff --cached` is everything
accepted so far. Run `:review` again at any time to carry on.

## Care

- Rejecting edits the file on disk. Wyrd does not reload a file that changed outside it, so
  a buffer of that file that is open, and then saved, would bring the hunk back. Close that buffer and open the file again
  afterwards. Rejections stay undoable with `u`, across reviews of the same repository,
  until Wyrd is closed.
- New files the agent created are not diffs; the window counts them ("2 new files not
  shown"). Binary files and pure renames or mode changes have no hunks and are skipped.
- A reject that no longer fits, because the file was edited since, is refused by git and
  nothing changes.

## Remove

```text
:plugins remove review
```

Then take `require("review")` out of your `init.lua`. Newer Wyrd versions comment it out
for you, and turn it back on if you add the plugin again. Restart Wyrd.

## Credits

By NitinC09, written with AI assistance. The idea of a screen for reviewing what an AI agent changed comes from the showcase of
[mochi.nvim](https://github.com/kawre/mochi.nvim). The review itself is built on `git diff` and
`git apply`; no code was copied from another plugin.

Licensed under MPL-2.0, like the rest of this repository.
