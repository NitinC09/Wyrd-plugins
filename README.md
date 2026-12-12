# wyrd-plugins

Plugins for [Wyrd](https://github.com/NitinC09/Wyrd), one per folder.

| Plugin | What it does |
|---|---|
| [dashboard](dashboard) | A start screen with recent files, projects and activity |

## Install

Ask for a plugin by this repository and its folder in `~/.config/wyrd/init.lua`,
then set it up as its README says:

```lua
wyrd.plugins.use("NitinC09/wyrd-plugins:dashboard")
require("dashboard").setup({})
```

Run `:plugins install` and restart Wyrd. Each plugin you take from here is pinned on
its own in `plugins.lock`. `:plugins update` moves a plugin only when its folder
changed, and `:plugins rollback name` undoes one plugin's update without touching
the others.

To change a plugin, copy its folder to `~/.config/wyrd/plugins/` and edit it there.
Your own copy is used before the installed one.

## Adding a plugin

Each folder holds a `wyrd-plugin.toml` with the plugin API it is written for, its
modules under `lua/`, and a README. See
[Writing a plugin](https://github.com/NitinC09/Wyrd/blob/main/docs/plugins.md#writing-a-plugin).
`sh check.sh` checks every folder the way pull requests are checked; it needs
`luajit`.

## License

MPL-2.0
