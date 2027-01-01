# wyrd-plugins

Plugins for [Wyrd](https://github.com/NitinC09/Wyrd), one per folder.

| Plugin | What it does |
|---|---|
| [ai](ai) | Ask local (Ollama, LM Studio, vLLM) or hosted models, with keys from the environment or a command |
| [dashboard](dashboard) | A start screen with recent files, projects and activity |
| [explorer](explorer) | A tree of folders at the side, for opening files |
| [gitgutter](gitgutter) | Marks in the gutter for lines added, changed or removed since the last commit |
| [review](review) | Go through an agent's changes hunk by hunk: stage, reject, undo |

## Install

Add a plugin from Wyrd, then set it up in `~/.config/wyrd/init.lua` as its README
says:

```text
:plugins add NitinC09/wyrd-plugins:dashboard
```

```lua
require("dashboard").setup({})
```

The plugin and its commit are recorded in `~/.config/wyrd/package.toml`; with that
file in your config, Wyrd installs the same version on a new machine when it first
starts. Each plugin taken from here is pinned on its own: `:plugins update` moves a
plugin only when its folder changed, and `:plugins rollback name` undoes one
plugin's update without touching the others.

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
