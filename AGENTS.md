# AGENTS.md
# Agentic coding guidelines for termite.nvim

termite.nvim is a stacking float terminal manager for Neovim, written in Lua.

## Project Structure

```
lua/termite/
  init.lua         - Main module, public API (toggle, create, focus_next, etc.)
  config.lua       - Configuration defaults and setup
  state.lua        - Shared mutable state (terminals list, visibility flags)
  terminal.lua     - Terminal creation, lifecycle, buffer management
  layout/init.lua  - Layout module entry
  layout/stack.lua - Window geometry: positioning, sizing, reflow
  borders.lua      - Border character definitions
  highlights.lua   - Highlight group setup
  health.lua       - :checkhealth termite checks
plugin/termite.lua - Autoloaded: autocmds and user commands
tests/
  test_termite.lua - Plain-Lua test suite (nvim --headless -l, no Plenary)
justfile           - Task runner (test, lint, types, format, demo)
demo/              - VHS tape + scripts that record assets/demo.gif
doc/termite.txt    - Vimdoc help
assets/demo.gif    - Demo recording shown in README
```

## Commands

```bash
just test                  # Run all tests
just lint                  # Run luacheck linter
just types                 # Type-check with EmmyLua (needs emmylua_check)
just format                # Format code with stylua
just format-check          # Check formatting without rewriting
just check                 # Run format-check, lint, and test
just demo                  # Re-record assets/demo.gif (needs vhs)
```

## Code Style

### Formatting

**StyLua** handles all formatting via `.stylua.toml`:
- Column width: 120
- Indent: Spaces (width 2)
- Quote style: AutoPreferDouble
- Call parentheses: Always
- Syntax: Lua52
- Never manually format; always run `just format`

### Module Structure

```lua
-- termite.nvim
-- Brief description

local config = require("termite.config")
local M = {}

-- Section {{{

M.public_function = function()
  -- implementation
end

-- Helper functions {{{
local function helper()
  -- implementation
end
-- }}}

-- }}}

return M
-- vim: foldmethod=marker:foldmarker={{{,}}}:foldlevel=0
```

### Naming Conventions

- **snake_case** for functions, variables, and modules
- **UPPER_CASE** for module-level constants (e.g., `DEFAULTS`, `SUBCOMMANDS`)
- Descriptive names; avoid abbreviations except well-known ones (buf, win, opts, idx)

### Imports

Group all `require` at top. Use `local M = require("termite.module")` pattern.

### Comments

- **NO inline comments** - code should be self-documenting
- File header: `-- termite.nvim` + brief description
- Use fold markers `-- {{{` and `-- }}}` for organization
- End-of-file: `-- vim: foldmethod=marker:foldmarker={{{,}}}:foldlevel=0`
- NOTE comments acceptable for explaining non-obvious behavior
- EmmyLua annotations (`---@param`, `---@type`, `---@cast`) are expected where needed for `just types` to pass

### Error Handling

Always validate handles before use:
```lua
if term.win and vim.api.nvim_win_is_valid(term.win) then
  -- safe to use term.win
end
```

Use `pcall()` for operations that might fail:
```lua
pcall(vim.api.nvim_win_set_cursor, win, { line_count, 0 })
```

Use `vim.schedule()` for operations after async callbacks:
```lua
vim.schedule(function()
  if buf and vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_delete(buf, { force = true })
  end
end)
```

### Neovim API Usage

- Prefer `vim.api.nvim_*` over deprecated `vim.fn.*`
- Use `vim.tbl_deep_extend("force", default, override)` for merging options
- Create autocmds with `vim.api.nvim_create_autocmd()`
- Use `vim.keymap.set()` with `buffer = bufnr` for buffer-local maps
- Apply window options via `vim.wo[win][opt] = val`

### Terminal Operations

- Terminal buffers: scratch buffers (`nvim_create_buf(false, true)`)
- Windows: floating windows with `nvim_open_win()`, `relative = "editor"`
- Shell process: `vim.fn.jobstart(shell, { term = true, on_exit = ... })`
- Cleanup: BufWipeout autocmd removes from terminal stack

### Configuration

- Default values in module-level `DEFAULTS` table
- `M.setup(opts)` merges with `vim.tbl_deep_extend("force", ...)`
- Access via `require("termite.config").values`

### Testing

Tests are a plain-Lua suite in `tests/test_termite.lua`, run headless with `nvim -l` (no Plenary, no busted):

Reset modules for fresh state with the `reset_modules()` / `fresh_termite()` helpers, and clean up terminals with `cleanup(state)`:

```lua
local termite, state = fresh_termite()
termite.create()
eq(#state.terminals, 1, "create adds a terminal")
cleanup(state)
```

- Assert with `eq(actual, expected, msg)` and `same(actual, expected, msg)`
- Group cases in local `*_tests()` functions called from `main()`
- Keep each case independent: reset, act, assert, clean up

### Key Principles

1. **State is centralized** in `state.lua` - terminals, visibility flags, editor window ref
2. **Layout logic is pure** in `layout/stack.lua` - no side effects, returns config tables
3. **Terminal lifecycle** in `terminal.lua` - creates, shows, hides, closes terminals
4. **Public API** in `init.lua` - coordinates other modules, handles user actions
5. **Autoload behavior** in `plugin/termite.lua` - user commands and global autocmds
6. **Health checks** in `health.lua` - `:checkhealth termite`, stub-testable via an injected reporter

## Git Commit Style

Follow Conventional Commits with scope:

- `feat(component)` - New feature (e.g., `feat(terminal) add winbar`)
- `fix(component)` - Bug fix (e.g., `fix(layout) corner borders`)
- `docs:` - Documentation only
- `refactor(component)` - Code restructuring without behavior change
- `test(component)` - Test additions or fixes
- `chore:` - Build/tooling changes

Scope examples: `terminal`, `layout`, `config`, `state`, `highlights`, `keymaps`

Releases are cut by release-please from Conventional Commits on `main` (see `release-please-config.json`); do not hand-edit `CHANGELOG.md` or `.release-please-manifest.json`.

## CI Workflow

CI runs on push/PR to main branch:
- Format check with StyLua
- Lint with luacheck
- Type-check with EmmyLua
- Tests on Ubuntu (Neovim v0.9.5 and stable) and Windows (stable)

Run `just check` (and `just types`) locally before pushing.
