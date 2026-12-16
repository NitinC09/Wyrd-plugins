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

Needs Wyrd 0.3 or later. In Wyrd:

```text
:plugins add NitinC09/wyrd-plugins:dashboard
```

Then in `~/.config/wyrd/init.lua`, and restart Wyrd:

```lua
require("dashboard").setup({})
```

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
details come from `git`. With Wyrd 0.4 and later it runs in the background: the
dashboard opens at once and fills in as git answers, and it fits itself again when
the terminal is resized or the theme changes. On 0.3, git runs before the dashboard
shows. Without git, the project tiles stay empty.

## Remove

```text
:plugins remove dashboard
```

Then take `require("dashboard")` out of your `init.lua`. Newer Wyrd versions comment it out
for you, and turn it back on if you add the plugin again. Restart Wyrd.

## Credits

By NitinC09, written with AI assistance. A start screen after the welcome dashboard in the showcase of
[mochi.nvim](https://github.com/kawre/mochi.nvim). The design is theirs; the code is written
for Wyrd from scratch.

Licensed under MPL-2.0, like the rest of this repository.
