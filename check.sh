#!/bin/sh
# Checks every plugin folder: a manifest naming the plugin API, a README, modules
# under lua/ that LuaJIT compiles, and a line in the README's table.
set -eu

status=0
fail() {
    echo "$1" >&2
    status=1
}

found=0
for dir in */; do
    plugin=${dir%/}
    found=1
    [ -f "$plugin/wyrd-plugin.toml" ] || fail "$plugin: no wyrd-plugin.toml"
    if [ -f "$plugin/wyrd-plugin.toml" ]; then
        grep -Eq '^[[:space:]]*api[[:space:]]*=[[:space:]]*[0-9]+[[:space:]]*$' "$plugin/wyrd-plugin.toml" \
            || fail "$plugin: wyrd-plugin.toml has no api = <version> line"
    fi
    [ -f "$plugin/README.md" ] || fail "$plugin: no README.md"
    [ -d "$plugin/lua" ] || fail "$plugin: no lua/ folder"
    grep -Fq "[$plugin]($plugin)" README.md || fail "$plugin: not listed in README.md"
done
[ "$found" = 1 ] || fail "no plugins found"

# Every Lua file, plugin or not, must compile.
lua_files=$(find . -name '*.lua' -not -path './.git/*')
for file in $lua_files; do
    luajit -b "$file" /dev/null || fail "$file: does not compile"
done

exit "$status"
