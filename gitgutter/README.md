# gitgutter

Marks in the line-number gutter for the lines that differ from git's last commit, as
the diff gutter in Helix and gitsigns in Neovim do.

| Mark | Meaning |
|---|---|
| `▍` green | A line was added |
| `▍` yellow | A line was changed |
| `▔` red | Lines were removed just above this one |

The colours are the theme's `diff.plus`, `diff.delta` and `diff.minus`.

Needs `git` on the path, and Wyrd 0.5.2 or later (it uses `wyrd.gutter`). Wyrd's plugin
API 1.

## Install

In Wyrd:

```text
:plugins add NitinC09/wyrd-plugins:gitgutter
```

Then in `~/.config/wyrd/init.lua`, unless Wyrd added it for you:

```lua
require("gitgutter").setup({})   -- adds :gitgutter, which turns it on or off
```

## Keys

| Key | Action |
|---|---|
| `]g` `[g` | Next, previous change |
| `]G` `[G` | Last, first change |

`setup({ keys = { next = "]g" } })` changes one, `keys = false` leaves them all off.

## Use

The marks are worked out when a file is opened or saved and when insert mode is left, so
they do not follow the text while typing. `:gitgutter` turns them off and on.

Files that are not in a repository or not committed yet get no marks. The comparison is
with the last commit (`HEAD`), so staging a change does not clear its mark.
