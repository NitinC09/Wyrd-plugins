# explorer

A file explorer for [Wyrd](https://github.com/NitinC09/Wyrd): a tree of folders in a
window at the right edge, for browsing a project and opening files from it, as
`Space e` does in Helix.

Needs a Wyrd that has `wyrd.fs` (the release after 0.5.2). Wyrd's plugin API 1.

## Install

In Wyrd:

```text
:plugins add NitinC09/wyrd-plugins:explorer
```

Then in `~/.config/wyrd/init.lua`, unless Wyrd added it for you:

```lua
require("explorer").setup({})   -- adds :explorer, <space>e and <space>E
```

## Use

`Space e` opens the tree at the folder Wyrd was started in, `Space E` at the folder of
the file being edited. Either key, or `:explorer`, closes it again.

| Key | Action |
|---|---|
| `j` `k`, `Down` `Up` | Move |
| `Ctrl-d` `Ctrl-u` | Move ten rows |
| `g` `G` | First, last row |
| `Enter` `l` | Open the file, or open or close the folder |
| `h` | Close the folder, or go to the folder the row is in |
| `=` | Make the folder the root |
| `-` `Backspace` | Make the parent folder the root |
| `.` | Show or hide dotfiles |
| `r` | Read the folders again |
| `q` `Esc` | Close |

Opening a file closes the tree. It only browses: making, moving and deleting files
is left to the shell (`:term`).

## Options

```lua
require("explorer").setup({
  width = 36,                        -- cells
  hidden = false,                    -- start with dotfiles shown
  keys = { open = "<space>e", here = "<space>E" },   -- or keys = false
})
```
