# termite.nvim justfile
# Stacking float terminal manager for Neovim.

# Show help
help:
    @just --list

# Run the test suite headless
test:
    #!/usr/bin/env bash
    set -euo pipefail
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    XDG_DATA_HOME="$tmp/data" nvim --headless -u NONE --noplugin -l "tests/test_termite.lua"

# Lint Lua code with luacheck
lint:
    luacheck lua/ plugin/ tests/

# Type-check Lua with EmmyLua; needs emmylua_check on PATH
types:
    emmylua_check . --warnings-as-errors

# Format Lua code with stylua
format:
    stylua lua/ plugin/ tests/

# Check formatting without rewriting (use `just format` to fix)
format-check:
    stylua --check lua/ plugin/ tests/

# Run all checks
check: format-check lint test

# Re-recording happens in your own Neovim config. Needs vhs and a config
# with termite's keys mapped; see demo/demo.tape.

# Re-record assets/demo.gif
demo:
    bash demo/setup.sh
    vhs demo/demo.tape
    @echo "wrote assets/demo.gif"
