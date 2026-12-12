# dashboard

A start screen for [Wyrd](https://github.com/NitinC09/Wyrd), after the welcome
dashboard in [mochi.nvim](https://github.com/kawre/mochi.nvim)'s showcase.

It opens when Wyrd starts without a file, and shows:

- the name in large letters, in a gradient taken from the theme
- a greeting, the date, Wyrd's version and the theme
- actions with their keys
- tiles for recent files, the git projects they belong to (branch, changed
  files, commits ahead), and the current project's commits over 18 weeks

It takes its colours from whatever theme is shown, and fits as many tiles as the
terminal has room for.

## Install

Needs a Wyrd built from `main` until 0.3 is released. In `~/.config/wyrd/init.lua`:

```lua
wyrd.plugins.use("NitinC09/wyrd-plugins:dashboard")
require("dashboard").setup({})
```

Then run `:plugins install` and restart Wyrd.

## Keys

| Key | Action |
|---|---|
| `f` | Find a file |
| `r` `p` | Go to recent files or projects |
| `j` `k` | Move in the list |
| `h` `l` `Tab` | Switch between the lists |
| `Enter` | Open the file, or a project's most recent file |
| `n` `Esc` | Close the dashboard for an empty buffer |
| `t` | Choose a theme |
| `c` | Open your `init.lua` |
| `q` | Quit |

Opening a file or entering insert mode closes it too. `:dashboard` brings it back.

## Options

```lua
require("dashboard").setup({
  -- Lines to show instead of the name, such as a logo of your own.
  header = { "a logo", "of a few lines" },
  -- Leave out the greeting line.
  greeting = false,
  -- Your own actions in place of the ones above.
  actions = {
    { key = "f", label = "Files", run = function() wyrd.action("file_picker") end },
    { key = "b", label = "Buffers", run = function() wyrd.action("buffer_picker") end },
  },
})
```

## Notes

Recent files are kept in Wyrd's data folder, in `dashboard-recent.txt`. Project
details come from `git`, run once for each project when the dashboard opens; without
git, the tiles stay empty.
