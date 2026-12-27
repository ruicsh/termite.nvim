-- Run with `just test` (nvim --headless -u NONE --noplugin -l tests/test_termite.lua).
vim.opt.rtp:append(vim.fn.getcwd())

local checks = 0

---@param actual unknown
---@param expected unknown
---@param msg string
local function eq(actual, expected, msg)
  checks = checks + 1
  if actual ~= expected then
    error(string.format("%s: expected %s, got %s", msg, vim.inspect(expected), vim.inspect(actual)), 2)
  end
end

---@param actual unknown
---@param expected unknown
---@param msg string
local function same(actual, expected, msg)
  checks = checks + 1
  if not vim.deep_equal(actual, expected) then
    error(string.format("%s: expected %s, got %s", msg, vim.inspect(expected), vim.inspect(actual)), 2)
  end
end

---@param haystack unknown
---@param needle string
---@param msg string
local function contains(haystack, needle, msg)
  checks = checks + 1
  if type(haystack) ~= "string" or not haystack:find(needle, 1, true) then
    error(string.format("%s: %q not found in %s", msg, needle, vim.inspect(haystack)), 2)
  end
end

local function reset_modules()
  for _, name in ipairs({
    "termite",
    "termite.borders",
    "termite.config",
    "termite.health",
    "termite.highlights",
    "termite.init",
    "termite.layout",
    "termite.layout.stack",
    "termite.state",
    "termite.terminal",
  }) do
    package.loaded[name] = nil
  end
end

---@param state table
local function cleanup(state)
  local terms = {}
  for _, term in ipairs(state.terminals) do
    terms[#terms + 1] = term
  end
  for _, term in ipairs(terms) do
    if term.win and vim.api.nvim_win_is_valid(term.win) then
      vim.api.nvim_win_close(term.win, true)
    end
    if term.buf and vim.api.nvim_buf_is_valid(term.buf) then
      vim.api.nvim_buf_delete(term.buf, { force = true })
    end
  end
  state.terminals = {}
  state.visible = false
  state.maximized_idx = nil
  state.last_editor_winnr = nil
  state.last_focused_idx = nil
  state.next_count = 1
end

local shared_editor_buf ---@type integer|nil

---@return integer
local function editor_buf()
  if not shared_editor_buf or not vim.api.nvim_buf_is_valid(shared_editor_buf) then
    shared_editor_buf = vim.api.nvim_create_buf(false, true)
  end
  ---@cast shared_editor_buf integer
  vim.api.nvim_set_current_buf(shared_editor_buf)
  return shared_editor_buf
end

---@return table, table
local function fresh_termite()
  reset_modules()
  local termite = require("termite")
  local state = require("termite.state")
  termite.setup()
  editor_buf()
  return termite, state
end

---@return table, table, table
local function fresh_terminal()
  reset_modules()
  local config = require("termite.config")
  local state = require("termite.state")
  local terminal = require("termite.terminal")
  config.setup({})
  editor_buf()
  return terminal, state, config
end

local function borders_tests()
  local borders = require("termite.borders")

  eq(borders.light.vertical, "│", "light vertical")
  eq(borders.light.horizontal, "─", "light horizontal")
  eq(borders.light.vertical_left, "├", "light vertical_left")
  eq(borders.light.vertical_right, "┤", "light vertical_right")
  eq(borders.light.horizontal_down, "┬", "light horizontal_down")
  eq(borders.light.horizontal_up, "┴", "light horizontal_up")

  eq(borders.heavy.vertical, "┃", "heavy vertical")
  eq(borders.heavy.horizontal, "━", "heavy horizontal")
  eq(borders.heavy.vertical_left, "┣", "heavy vertical_left")
  eq(borders.heavy.vertical_right, "┫", "heavy vertical_right")

  eq(borders.double.vertical, "║", "double vertical")
  eq(borders.double.horizontal, "═", "double horizontal")
  eq(borders.double.vertical_left, "╠", "double vertical_left")
  eq(borders.double.vertical_right, "╣", "double vertical_right")

  eq(borders["double-dash"].vertical, "╎", "double-dash vertical")
  eq(borders["double-dash"].horizontal, "╌", "double-dash horizontal")
  eq(borders["double-dash"].vertical_left, "╟", "double-dash vertical_left")
  eq(borders["double-dash"].vertical_right, "╢", "double-dash vertical_right")

  eq(borders["triple-dash"].vertical, "┆", "triple-dash vertical")
  eq(borders["triple-dash"].horizontal, "┄", "triple-dash horizontal")
  eq(borders["triple-dash"].vertical_left, "┝", "triple-dash vertical_left")
  eq(borders["triple-dash"].vertical_right, "┥", "triple-dash vertical_right")

  eq(borders["quadruple-dash"].vertical, "┊", "quadruple-dash vertical")
  eq(borders["quadruple-dash"].horizontal, "┈", "quadruple-dash horizontal")
  eq(borders["quadruple-dash"].vertical_left, "┝", "quadruple-dash vertical_left")
  eq(borders["quadruple-dash"].vertical_right, "┥", "quadruple-dash vertical_right")

  local required_keys = {
    "vertical",
    "horizontal",
    "vertical_left",
    "vertical_right",
    "horizontal_down",
    "horizontal_up",
  }
  for style, chars in pairs(borders) do
    for _, key in ipairs(required_keys) do
      eq(chars[key] ~= nil, true, string.format("style '%s' missing key '%s'", style, key))
    end
    for key, char in pairs(chars) do
      eq(vim.fn.strcharlen(char), 1, string.format("style '%s' key '%s' is not single-width", style, key))
    end
  end
end

local function config_tests()
  reset_modules()
  local config = require("termite.config")

  config.setup()
  eq(config.values.width, 0.5, "default width")
  eq(config.values.height, 0.5, "default height")
  eq(config.values.position, "right", "default position")
  eq(config.values.border, "light", "default border")
  eq(config.values.shell, nil, "default shell")
  eq(config.values.start_insert, true, "default start_insert")
  eq(config.values.click_to_insert, true, "default click_to_insert")
  eq(config.values.winbar, true, "default winbar")

  config.setup({ width = 0.8, position = "left", shell = "/bin/zsh" })
  eq(config.values.width, 0.8, "merged width")
  eq(config.values.position, "left", "merged position")
  eq(config.values.shell, "/bin/zsh", "merged shell")
  eq(config.values.height, 0.5, "merged height keeps default")
  eq(config.values.border, "light", "merged border keeps default")

  config.setup({})
  eq(config.values.keymaps.toggle, "<c-bslash>", "default toggle keymap")
  eq(config.values.keymaps.create, "<c-t>", "default create keymap")
  eq(config.values.keymaps.next, "<c-n>", "default next keymap")
  eq(config.values.keymaps.prev, "<c-p>", "default prev keymap")
  eq(config.values.keymaps.focus_editor, "<c-e>", "default focus_editor keymap")
  eq(config.values.keymaps.normal_mode, "<c-[>", "default normal_mode keymap")
  eq(config.values.keymaps.maximize, "<c-z>", "default maximize keymap")
  eq(config.values.keymaps.close, "q", "default close keymap")

  config.setup({ keymaps = { toggle = "<leader>t", create = "<leader>c" } })
  eq(config.values.keymaps.toggle, "<leader>t", "overridden toggle keymap")
  eq(config.values.keymaps.create, "<leader>c", "overridden create keymap")
  eq(config.values.keymaps.next, "<c-n>", "partial keymap override keeps next")

  config.setup({ wo = { signcolumn = "no" } })
  eq(config.values.wo.signcolumn, "no", "window option override")

  config.setup({ highlights = { border_active = { fg = "#00ff00", bg = "NONE" } } })
  same(config.values.highlights.border_active, { fg = "#00ff00", bg = "NONE" }, "highlight table override")
  eq(config.values.highlights.border_inactive, "TermiteBorderNC", "partial highlight override keeps inactive")

  for _, pos in ipairs({ "left", "right", "top", "bottom" }) do
    config.setup({ position = pos })
    eq(config.values.position, pos, "position " .. pos)
  end

  local styles = { "light", "heavy", "double", "double-dash", "triple-dash", "quadruple-dash" }
  for _, style in ipairs(styles) do
    config.setup({ border = style })
    eq(config.values.border, style, "border " .. style)
  end

  config.setup({ border = "light" })
  local chars = config.get_border_chars()
  eq(chars.vertical, "│", "light border chars vertical")
  eq(chars.horizontal, "─", "light border chars horizontal")

  config.setup({ border = "heavy" })
  chars = config.get_border_chars()
  eq(chars.vertical, "┃", "heavy border chars vertical")
  eq(chars.horizontal, "━", "heavy border chars horizontal")

  config.setup({ border = "double" })
  chars = config.get_border_chars()
  eq(chars.vertical, "║", "double border chars vertical")
  eq(chars.horizontal, "═", "double border chars horizontal")

  config.setup({ border = "double-dash" })
  chars = config.get_border_chars()
  eq(chars.vertical, "╎", "double-dash border chars vertical")
  config.setup({ border = "triple-dash" })
  chars = config.get_border_chars()
  eq(chars.vertical, "┆", "triple-dash border chars vertical")
  config.setup({ border = "quadruple-dash" })
  chars = config.get_border_chars()
  eq(chars.vertical, "┊", "quadruple-dash border chars vertical")

  config.setup({ border = "unknown" })
  chars = config.get_border_chars()
  eq(chars.vertical, "│", "unknown border falls back to light")

  config.setup({ border = "light" })
  local chars1 = config.get_border_chars()
  local chars2 = config.get_border_chars()
  eq(chars1.vertical, chars2.vertical, "same style returns same chars")

  config.setup({})
  eq(config.values.width, 0.5, "empty setup width")
  eq(config.values.position, "right", "empty setup position")

  config.setup({ width = 0.0 })
  eq(config.values.width, 0.0, "width 0.0")
  config.setup({ width = 1.0 })
  eq(config.values.width, 1.0, "width 1.0")
  config.setup({ height = 0.0 })
  eq(config.values.height, 0.0, "height 0.0")
  config.setup({ height = 1.0 })
  eq(config.values.height, 1.0, "height 1.0")
end

local function highlights_tests()
  reset_modules()
  local config = require("termite.config")
  local highlights = require("termite.highlights")

  eq(highlights.BORDER_ACTIVE, "TermiteBorder", "BORDER_ACTIVE")
  eq(highlights.BORDER_INACTIVE, "TermiteBorderNC", "BORDER_INACTIVE")
  eq(highlights.BORDER_SINGLE, "TermiteBorderSingle", "BORDER_SINGLE")
  eq(highlights.WINBAR, "TermiteWinbar", "WINBAR")

  config.setup({})
  highlights.setup()
  local active = vim.api.nvim_get_hl(0, { name = "TermiteBorder" })
  eq(active ~= nil, true, "default highlight groups created")

  config.setup({
    highlights = {
      border_active = { fg = "#ff0000", bg = "NONE" },
      border_inactive = { fg = "#888888", bg = "NONE" },
    },
  })
  highlights.setup()
  active = vim.api.nvim_get_hl(0, { name = "TermiteBorder" })
  eq(active.fg, 0xff0000, "user highlight table applied")

  eq(highlights.resolve_hl("ErrorMsg", highlights.BORDER_ACTIVE), "ErrorMsg", "resolve_hl string as-is")
  eq(
    highlights.resolve_hl({ fg = "#00ff00" }, highlights.BORDER_ACTIVE),
    "TermiteBorder",
    "resolve_hl table returns default"
  )
  eq(highlights.resolve_hl(nil, highlights.BORDER_ACTIVE), "TermiteBorder", "resolve_hl nil returns default")
  eq(highlights.resolve_hl("ErrorMsg", highlights.BORDER_ACTIVE), "ErrorMsg", "resolve_hl active string")
  eq(highlights.resolve_hl({ link = "Foo" }, highlights.BORDER_ACTIVE), "TermiteBorder", "resolve_hl active table")
  eq(highlights.resolve_hl(nil, highlights.BORDER_INACTIVE), "TermiteBorderNC", "resolve_hl inactive nil")
  eq(highlights.resolve_hl({}, highlights.BORDER_SINGLE), "TermiteBorderSingle", "resolve_hl single table")
end

local function health_tests()
  reset_modules()
  local config = require("termite.config")
  config.setup({})

  local sections = {}
  local errors = {}
  local ok_msgs = {}
  local stub = {
    start = function(name)
      sections[#sections + 1] = name
    end,
    ok = function(msg)
      ok_msgs[#ok_msgs + 1] = msg
    end,
    warn = function() end,
    info = function() end,
    error = function(msg)
      errors[#errors + 1] = msg
    end,
  }

  require("termite.health").check(stub)
  eq(#sections, 3, "health reports three sections")
  eq(#errors, 0, "health has no errors in a bare setup")
  contains(table.concat(ok_msgs, "\n"), "Neovim >=", "health reports Neovim version")

  config.setup({ shell = "/nonexistent/termite-shell" })
  sections, errors, ok_msgs = {}, {}, {}
  require("termite.health").check(stub)
  eq(#errors, 1, "missing shell is a health error")
  contains(table.concat(errors, "\n"), "/nonexistent/termite-shell", "health names the missing shell")

  -- A shell command with arguments (e.g. `bash -l`) is valid: the check
  -- looks at the executable token only.
  if vim.o.shell ~= "" then
    config.setup({ shell = vim.o.shell .. " -l" })
    sections, errors, ok_msgs = {}, {}, {}
    require("termite.health").check(stub)
    eq(#errors, 0, "shell with arguments is not a health error")
    contains(table.concat(ok_msgs, "\n"), "shell found:", "health reports the shell with arguments")
  end
end

local function layout_tests()
  reset_modules()
  local saved_columns = vim.o.columns
  local saved_lines = vim.o.lines
  local saved_cmdheight = vim.o.cmdheight
  local saved_laststatus = vim.o.laststatus
  local saved_showtabline = vim.o.showtabline

  local config = require("termite.config")
  local highlights = require("termite.highlights")
  local layout = require("termite.layout")
  local terminal = require("termite.terminal")
  local state = require("termite.state")
  config.setup({ position = "right", width = 0.5 })

  ---@param columns integer
  ---@param lines integer
  ---@param cmdheight integer
  ---@param laststatus integer
  ---@param showtabline integer
  local function setup_vim(columns, lines, cmdheight, laststatus, showtabline)
    vim.o.columns = columns or 100
    vim.o.lines = lines or 50
    vim.o.cmdheight = cmdheight or 1
    vim.o.laststatus = laststatus or 2
    vim.o.showtabline = showtabline or 1
  end

  local function restore_vim()
    vim.o.columns = saved_columns
    vim.o.lines = saved_lines
    vim.o.cmdheight = saved_cmdheight
    vim.o.laststatus = saved_laststatus
    vim.o.showtabline = saved_showtabline
    cleanup(state)
  end

  setup_vim(100, 50, 1, 2, 1)
  local win_config = layout.get_win_config(1, 1)
  eq(win_config.anchor, "NE", "single terminal anchor")
  eq(win_config.relative, "editor", "single terminal relative")
  eq(win_config.style, "minimal", "single terminal style")
  eq(win_config.zindex, 50, "single terminal zindex")
  eq(win_config.width, 50, "single terminal width")
  eq(win_config.col, 100, "single terminal col")
  eq(win_config.height, 47, "single terminal height")

  local win_config_1 = layout.get_win_config(1, 2)
  eq(win_config_1.anchor, "NE", "first of two anchor")
  eq(win_config_1.row, 0, "first of two row")
  eq(win_config_1.height, 23, "first of two height")

  local total = 3
  local each_height = 15
  local win_config_2 = layout.get_win_config(2, total)
  local win_config_3 = layout.get_win_config(3, total)
  eq(layout.get_win_config(1, total).height, each_height, "first of three height")
  eq(win_config_2.height, each_height, "second of three height")
  eq(win_config_3.height, 15, "last of three gets remaining height")
  eq(layout.get_win_config(1, total).row, 0, "row of first of three")
  eq(win_config_2.row, 16, "row of second of three")
  eq(win_config_3.row, 32, "row of third of three")
  eq(win_config_3.border[5], " ", "last terminal invisible bottom border [5]")
  eq(win_config_3.border[6], " ", "last terminal invisible bottom border [6]")

  local two_1 = layout.get_win_config(1, 2)
  local two_2 = layout.get_win_config(2, 2)
  eq(two_1.border[5], "─", "first of two separator [5]")
  eq(two_1.border[6], "─", "first of two separator [6]")
  eq(two_2.border[5], " ", "last of two no separator [5]")
  eq(two_2.border[6], " ", "last of two no separator [6]")

  config.setup({ position = "right", width = 0.8 })
  setup_vim(100, 50, 1, 2, 1)
  eq(layout.get_win_config(1, 1).width, 80, "custom width fraction")

  config.setup({ position = "right", width = 0.1 })
  setup_vim(80, 24, 1, 2, 1)
  eq(layout.get_win_config(1, 1).width, 8, "minimum width")

  config.setup({ position = "right", width = 0.5 })
  setup_vim(100, 50, 2, 2, 1)
  eq(layout.get_win_config(1, 1).height, 46, "cmdheight accounted")
  setup_vim(100, 50, 1, 0, 1)
  eq(layout.get_win_config(1, 1).height, 48, "laststatus=0 accounted")
  setup_vim(100, 50, 1, 2, 2)
  eq(layout.get_win_config(1, 1).height, 46, "showtabline=2 accounted")

  -- top position
  config.setup({ position = "top", height = 0.3 })
  setup_vim(100, 50, 1, 2, 1)
  local top_config = layout.get_win_config(1, 1)
  eq(top_config.anchor, "NW", "top anchor")
  eq(top_config.height, 14, "top height")
  eq(top_config.row, 0, "top row")
  local top_1 = layout.get_win_config(1, 2)
  local top_2 = layout.get_win_config(2, 2)
  eq(top_1.col, 0, "top first col")
  eq(top_2.col > top_1.col, true, "top stacks left to right")
  eq(top_1.width, 49, "top first width")
  eq(top_2.width, 49, "top last width gets remaining")
  eq(top_1.border[3], "│", "top separator at right")
  eq(top_2.border[3], "", "top last has no right separator")

  -- bottom position
  config.setup({ position = "bottom", height = 0.3 })
  setup_vim(100, 50, 1, 2, 1)
  local bottom_config = layout.get_win_config(1, 1)
  eq(bottom_config.anchor, "SW", "bottom anchor")
  eq(bottom_config.row, 48, "bottom row")
  local bottom_1 = layout.get_win_config(1, 2)
  local bottom_2 = layout.get_win_config(2, 2)
  eq(bottom_1.col, 0, "bottom first col")
  eq(bottom_2.col > bottom_1.col, true, "bottom stacks left to right")
  eq(bottom_config.border[1], "─", "bottom border [1]")
  eq(bottom_config.border[2], "─", "bottom border [2]")

  -- left position
  config.setup({ position = "left", width = 0.5 })
  setup_vim(100, 50, 1, 2, 1)
  local left_config = layout.get_win_config(1, 1)
  eq(left_config.anchor, "NW", "left anchor")
  eq(left_config.col, 0, "left col")
  eq(layout.get_win_config(1, 2).border[4], "│", "left separator on right edge")

  -- build_highlighted_border
  config.setup({})
  highlights.setup()
  local border = { "", "", "│", "│", "│", "─", "", "│" }
  local result = layout.build_highlighted_border(border, "right", "active")
  eq(type(result[8]), "table", "active outer edge is highlighted tuple")
  eq(#result[8], 2, "active outer edge tuple length")
  result = layout.build_highlighted_border(border, "right", "inactive")
  eq(type(result[8]), "table", "inactive outer edge is highlighted tuple")
  eq(#result[8], 2, "inactive outer edge tuple length")
  result = layout.build_highlighted_border(border, "right", "single")
  eq(type(result[8]), "table", "single outer edge is highlighted tuple")
  eq(#result[8], 2, "single outer edge tuple length")

  local left_border = { "", "", "│", "│", "│", "─", "", "" }
  eq(type(layout.build_highlighted_border(left_border, "left", "active")[4]), "table", "left highlights [4]")
  local top_border = { "─", "─", "│", "│", "┬", "─", "─", "" }
  eq(type(layout.build_highlighted_border(top_border, "top", "active")[6]), "table", "top highlights [6]")
  eq(type(layout.build_highlighted_border(top_border, "bottom", "active")[2]), "table", "bottom highlights [2]")

  -- reflow
  config.setup({ position = "right", width = 0.5 })
  setup_vim(100, 50, 1, 2, 1)
  editor_buf()
  local term = terminal.create()
  ---@cast term TermiteTerminal
  eq(vim.api.nvim_win_is_valid(term.win), true, "created terminal window valid")
  layout.reflow()
  eq(vim.api.nvim_win_is_valid(term.win), true, "window valid after reflow")
  cleanup(state)
  local ok_reflow = pcall(layout.reflow)
  eq(ok_reflow, true, "reflow with no terminals does not error")

  restore_vim()
end

local function state_tests()
  local termite, state = fresh_termite()
  same(state.terminals, {}, "terminals starts empty")
  eq(state.visible, false, "visible starts false")
  eq(state.maximized_idx, nil, "maximized_idx starts nil")
  eq(state.last_editor_winnr, nil, "last_editor_winnr starts nil")
  eq(state.last_focused_idx, nil, "last_focused_idx starts nil")
  eq(state.next_count, 1, "next_count starts at 1")

  eq(state.next_count, 1, "next_count before create")
  termite.create()
  eq(state.next_count, 2, "next_count increments on create")
  termite.create()
  eq(state.next_count, 3, "next_count increments again")
  cleanup(state)

  termite, state = fresh_termite()
  eq(#state.terminals, 0, "no terminals before create")
  termite.create()
  eq(#state.terminals, 1, "create adds to terminals list")
  eq(state.terminals[1] ~= nil, true, "created terminal entry exists")
  eq(state.terminals[1].buf ~= nil, true, "created terminal has buf")
  eq(state.terminals[1].win ~= nil, true, "created terminal has win")
  eq(state.visible, true, "visible after create")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  eq(state.last_focused_idx, 1, "last_focused_idx after first create")
  termite.create()
  eq(state.last_focused_idx, 2, "last_focused_idx after second create")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  eq(#state.terminals, 2, "two terminals before close_current")
  termite.close_current()
  eq(#state.terminals, 1, "close_current removes terminal")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  eq(state.visible, true, "visible before closing last")
  termite.close_current()
  eq(state.visible, false, "visible false when last terminal closed")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  eq(state.last_focused_idx, 3, "last_focused_idx after three creates")
  termite.close_current()
  eq(state.last_focused_idx, 3, "last_focused_idx preserved on close")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  eq(state.maximized_idx, 3, "third terminal maximized")
  termite.close_current()
  eq(state.maximized_idx, nil, "maximized_idx cleared closing maximized terminal")
  eq(#state.terminals, 2, "two terminals after closing maximized")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  eq(state.visible, true, "visible after create for toggle")
  termite.toggle()
  eq(state.visible, false, "toggle hides")
  termite.toggle()
  eq(state.visible, true, "toggle shows again")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  eq(state.maximized_idx, 2, "maximized before hide")
  termite.toggle()
  eq(state.maximized_idx, nil, "maximized_idx cleared on hide")
  cleanup(state)

  termite, state = fresh_termite()
  local editor_win = vim.api.nvim_get_current_win()
  eq(state.last_editor_winnr, nil, "last_editor_winnr nil before toggle from editor")
  termite.toggle()
  eq(state.last_editor_winnr, editor_win, "toggle saves editor window")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  eq(state.last_focused_idx, 3, "last_focused before focus_next")
  termite.focus_next()
  eq(state.last_focused_idx, 1, "focus_next wraps to first")
  termite.focus_next()
  eq(state.last_focused_idx, 2, "focus_next advances")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  eq(state.last_focused_idx, 3, "last_focused before focus_prev")
  termite.focus_prev()
  eq(state.last_focused_idx, 2, "focus_prev goes back")
  termite.focus_prev()
  eq(state.last_focused_idx, 1, "focus_prev goes back again")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  eq(state.last_focused_idx, 2, "last_focused before hide/show")
  termite.toggle()
  eq(state.last_focused_idx, 2, "last_focused preserved on hide")
  termite.toggle()
  eq(state.last_focused_idx, 2, "last_focused preserved on show")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  eq(state.maximized_idx, nil, "not maximized before toggle_maximize")
  termite.toggle_maximize()
  eq(state.maximized_idx, 1, "maximized after toggle_maximize")
  termite.toggle_maximize()
  eq(state.maximized_idx, nil, "maximized cleared on restore")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  eq(state.maximized_idx, 2, "maximized before create")
  termite.create()
  eq(state.maximized_idx, nil, "maximized_idx cleared on create")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  local original_idx = state.last_focused_idx
  termite.focus_next()
  eq(state.last_focused_idx, original_idx, "focus_next prevented when maximized")
  termite.focus_prev()
  eq(state.last_focused_idx, original_idx, "focus_prev prevented when maximized")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  eq(state.maximized_idx, 3, "maximized before rapid cycles")
  termite.close_current()
  eq(state.maximized_idx, nil, "closing maximized clears maximized_idx")
  eq(#state.terminals, 2, "two terminals left after closing maximized")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.close_current()
  termite.create()
  termite.create()
  termite.close_current()
  termite.close_current()
  eq(#state.terminals, 1, "rapid create/close leaves one terminal")
  eq(state.visible, true, "rapid create/close stays visible")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  termite.close_current()
  termite.close_current()
  eq(#state.terminals, 0, "all terminals closed")
  eq(state.visible, false, "not visible after all closed")
  eq(state.maximized_idx, nil, "maximized_idx nil after all closed")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  local original_count = state.next_count
  eq(original_count, 4, "next_count after three creates")
  termite.close_current()
  termite.create()
  eq(state.next_count, 5, "next_count never resets")
  cleanup(state)

  termite, state = fresh_termite()
  editor_win = vim.api.nvim_get_current_win()
  termite.create()
  eq(vim.api.nvim_get_current_win() ~= editor_win, true, "create moves focus off editor")
  termite.focus_editor()
  eq(vim.api.nvim_get_current_win(), editor_win, "focus_editor returns to saved editor")
  cleanup(state)

  termite, state = fresh_termite()
  vim.cmd("split")
  vim.cmd("q")
  termite.create()
  if state.last_editor_winnr and vim.api.nvim_win_is_valid(state.last_editor_winnr) then
    vim.api.nvim_win_close(state.last_editor_winnr, true)
  end
  state.last_editor_winnr = nil
  termite.focus_editor()
  local current_buf = vim.api.nvim_win_get_buf(vim.api.nvim_get_current_win())
  eq(vim.bo[current_buf].buftype ~= "terminal", true, "focus_editor fallback finds non-terminal window")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  eq(state.visible, true, "visible before toggle-hide")
  eq(#state.terminals, 2, "two terminals before toggle-hide")
  termite.toggle()
  eq(state.visible, false, "toggle hides when focused on terminal")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.focus_editor()
  termite.toggle()
  eq(state.visible, true, "toggle from editor keeps terminals visible")
  current_buf = vim.api.nvim_win_get_buf(vim.api.nvim_get_current_win())
  eq(vim.bo[current_buf].buftype, "terminal", "toggle from editor focuses terminal")
  cleanup(state)

  termite, state = fresh_termite()
  eq(#state.terminals, 0, "no terminals before toggle-create")
  termite.toggle()
  eq(#state.terminals, 1, "toggle creates a terminal when none exist")
  eq(state.visible, true, "toggle-created terminal visible")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  local last_idx = state.last_focused_idx
  eq(last_idx, 3, "last focused is third before focus_terminals")
  termite.focus_editor()
  termite.focus_terminals()
  eq(vim.api.nvim_get_current_win(), state.terminals[last_idx].win, "focus_terminals focuses last focused")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.toggle()
  eq(state.visible, false, "hidden before focus_terminals no-op")
  local original_win = vim.api.nvim_get_current_win()
  termite.focus_terminals()
  eq(vim.api.nvim_get_current_win(), original_win, "focus_terminals no-op when hidden")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  eq(#state.terminals, 2, "two terminals before remove_terminal")
  termite.remove_terminal(state.terminals[1])
  eq(#state.terminals, 1, "remove_terminal drops entry")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  eq(state.maximized_idx, 3, "third maximized before remove")
  termite.remove_terminal(state.terminals[1])
  eq(state.maximized_idx, 2, "maximized_idx adjusts when earlier terminal removed")
  cleanup(state)

  termite, state = fresh_termite()
  termite.create()
  termite.create()
  termite.create()
  termite.toggle_maximize()
  eq(state.maximized_idx, 3, "maximized before restore-siblings check")
  local visible_count = 0
  for _, term in ipairs(state.terminals) do
    if term.win and vim.api.nvim_win_is_valid(term.win) then
      visible_count = visible_count + 1
    end
  end
  eq(visible_count, 1, "only maximized terminal visible")
  termite.toggle_maximize()
  eq(state.maximized_idx, nil, "restore clears maximized_idx")
  visible_count = 0
  for _, term in ipairs(state.terminals) do
    if term.win and vim.api.nvim_win_is_valid(term.win) then
      visible_count = visible_count + 1
    end
  end
  eq(visible_count, 3, "all terminals visible after restore")
  cleanup(state)
end

local function terminal_tests()
  local terminal, state = fresh_terminal()
  local term = terminal.create()
  eq(term ~= nil, true, "create returns a terminal")
  eq(term.buf ~= nil, true, "created terminal has buf")
  eq(term.win ~= nil, true, "created terminal has win")
  eq(vim.api.nvim_buf_is_valid(term.buf), true, "created buf valid")
  eq(vim.api.nvim_win_is_valid(term.win), true, "created win valid")
  cleanup(state)

  terminal, state = fresh_terminal()
  eq(#state.terminals, 0, "no terminals before terminal.create")
  terminal.create()
  eq(#state.terminals, 1, "terminal.create adds to state")
  cleanup(state)

  terminal, state = fresh_terminal()
  local term1 = terminal.create()
  local term2 = terminal.create()
  eq(term1.count, 1, "first terminal count")
  eq(term2.count, 2, "second terminal count")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  eq(term.cwd, vim.fn.getcwd(), "terminal cwd is current directory")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  eq(term.config ~= nil, true, "terminal stores window config")
  eq(term.config.width ~= nil, true, "terminal config width")
  eq(term.config.height ~= nil, true, "terminal config height")
  eq(term.config.row ~= nil, true, "terminal config row")
  eq(term.config.col ~= nil, true, "terminal config col")
  cleanup(state)

  terminal, state = fresh_terminal()
  do
    local config = require("termite.config")
    config.setup({ wo = { number = false, relativenumber = false } })
    term = terminal.create()
    eq(vim.wo[term.win].number, false, "window option number applied")
    eq(vim.wo[term.win].relativenumber, false, "window option relativenumber applied")
  end
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  local has_toggle = false
  for _, km in ipairs(vim.api.nvim_buf_get_keymap(term.buf, "t")) do
    if km.desc and km.desc:match("Toggle") then
      has_toggle = true
      break
    end
  end
  eq(has_toggle, true, "buffer-local Toggle keymap set")
  eq(vim.bo[term.buf].buftype, "terminal", "terminal buffer buftype")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  local original_win = term.win
  vim.api.nvim_win_close(term.win, true)
  term.win = nil
  terminal.show(term)
  eq(term.win ~= nil, true, "show reopens hidden terminal")
  eq(vim.api.nvim_win_is_valid(term.win), true, "shown window valid")
  eq(term.win ~= original_win, true, "shown window is new")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  original_win = term.win
  terminal.show(term)
  eq(term.win, original_win, "show is no-op when already visible")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  vim.api.nvim_win_close(term.win, true)
  term.win = nil
  term.buf = nil
  terminal.show(term)
  eq(term.win, nil, "show is no-op with nil buf")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  vim.api.nvim_win_close(term.win, true)
  term.win = nil
  vim.api.nvim_buf_delete(term.buf, { force = true })
  term.buf = 99999
  terminal.show(term)
  eq(term.win, nil, "show is no-op with invalid buf")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  local win = term.win
  terminal.hide(term)
  eq(vim.api.nvim_win_is_valid(win), false, "hide closes window")
  eq(term.win, nil, "hide clears win")
  terminal.hide(term)
  eq(term.win, nil, "hide is no-op when already hidden")
  cleanup(state)

  terminal, state = fresh_terminal()
  term = terminal.create()
  win = term.win
  local buf = term.buf
  terminal.close(term)
  eq(vim.api.nvim_win_is_valid(win), false, "close closes window")
  eq(vim.api.nvim_buf_is_valid(buf), false, "close deletes buffer")
  eq(term.win, nil, "close clears win")
  eq(term.buf, nil, "close clears buf")
  cleanup(state)

  terminal, state = fresh_terminal()
  local keymap_buf = vim.api.nvim_create_buf(false, true)
  terminal.setup_keymaps(keymap_buf)
  has_toggle = false
  for _, km in ipairs(vim.api.nvim_buf_get_keymap(keymap_buf, "t")) do
    if km.desc and km.desc:match("Toggle") then
      has_toggle = true
      break
    end
  end
  eq(has_toggle, true, "setup_keymaps sets Toggle")
  vim.api.nvim_buf_delete(keymap_buf, { force = true })
  cleanup(state)

  terminal, state = fresh_terminal()
  do
    local config = require("termite.config")
    local original_create = config.values.keymaps.create
    config.values.keymaps.create = nil
    keymap_buf = vim.api.nvim_create_buf(false, true)
    terminal.setup_keymaps(keymap_buf)
    local has_create = false
    for _, km in ipairs(vim.api.nvim_buf_get_keymap(keymap_buf, "t")) do
      if km.desc and km.desc:match("Create") then
        has_create = true
        break
      end
    end
    eq(has_create, false, "setup_keymaps skips nil lhs")
    config.values.keymaps.create = original_create
    vim.api.nvim_buf_delete(keymap_buf, { force = true })
  end
  cleanup(state)
end

local function plugin_tests()
  local function fresh_plugin()
    reset_modules()
    local config = require("termite.config")
    local highlights = require("termite.highlights")
    local state = require("termite.state")
    require("termite")
    config.setup({})
    vim.cmd("source " .. vim.fn.getcwd() .. "/plugin/termite.lua")
    editor_buf()
    return config, highlights, state
  end

  ---@param win integer
  local function close_win(win)
    if win and vim.api.nvim_win_is_valid(win) then
      local buf = vim.api.nvim_win_get_buf(win)
      vim.api.nvim_win_close(win, true)
      if vim.api.nvim_buf_is_valid(buf) then
        vim.api.nvim_buf_delete(buf, { force = true })
      end
    end
  end

  ---@return integer
  local function make_editor_win()
    local buf = vim.api.nvim_create_buf(false, true)
    return vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      width = 10,
      height = 10,
      row = 0,
      col = 0,
    })
  end

  local _, _, state = fresh_plugin()
  eq(vim.api.nvim_get_commands({}).Termite ~= nil, true, ":Termite command exists")
  local cmd_ok, cmd_err = pcall(vim.cmd, "Termite")
  eq(cmd_ok, true, ":Termite with no arguments does not error: " .. tostring(cmd_err))
  eq(vim.api.nvim_get_commands({}).Termite.complete ~= nil, true, ":Termite provides completion")
  cleanup(state)

  _, _, state = fresh_plugin()
  local notified = false
  local original_notify = vim.notify
  vim.notify = function(msg, _level)
    if msg:match("unknown command") then
      notified = true
    end
  end
  vim.cmd("Termite unknown")
  vim.notify = original_notify
  eq(notified, true, ":Termite warns on unknown subcommand")
  cleanup(state)

  _, _, state = fresh_plugin()
  eq(
    #vim.api.nvim_get_autocmds({ group = "termite/plugin", event = "VimResized" }) > 0,
    true,
    "VimResized autocmd registered"
  )
  eq(
    #vim.api.nvim_get_autocmds({ group = "termite/plugin", event = "WinEnter" }) > 0,
    true,
    "WinEnter autocmd registered"
  )
  cleanup(state)

  -- WinEnter border highlight spy: records hl_type per terminal update.
  ---@return table, function
  local function spy_on_build_highlighted_border()
    local layout_stack = require("termite.layout.stack")
    local original = layout_stack.build_highlighted_border
    local captured = {}
    layout_stack.build_highlighted_border = function(border, position, hl_type)
      captured[#captured + 1] = hl_type
      return original(border, position, hl_type)
    end
    return captured, function()
      layout_stack.build_highlighted_border = original
    end
  end

  local _, highlights, state1 = fresh_plugin()
  highlights.setup()
  local terminal = require("termite.terminal")
  local editor_win = make_editor_win()
  local term = terminal.create()
  ---@cast term TermiteTerminal
  eq(#state1.terminals, 1, "one terminal for single spy case")
  vim.api.nvim_set_current_win(editor_win)
  local captured, restore = spy_on_build_highlighted_border()
  vim.api.nvim_set_current_win(term.win)
  restore()
  eq(#captured, 1, "single terminal updates border once")
  eq(captured[1], "single", "single terminal uses single highlight")
  close_win(editor_win)
  cleanup(state1)

  local _, highlights2, state2 = fresh_plugin()
  highlights2.setup()
  terminal = require("termite.terminal")
  editor_win = make_editor_win()
  local term1 = terminal.create()
  ---@cast term1 TermiteTerminal
  terminal.create()
  eq(#state2.terminals, 2, "two terminals for active spy case")
  vim.api.nvim_set_current_win(editor_win)
  captured, restore = spy_on_build_highlighted_border()
  vim.api.nvim_set_current_win(term1.win)
  restore()
  eq(#captured, 2, "two terminals update borders")
  eq(captured[1], "active", "focused terminal is active")
  eq(captured[2], "inactive", "other terminal is inactive")
  close_win(editor_win)
  cleanup(state2)

  local _, highlights3, state3 = fresh_plugin()
  highlights3.setup()
  terminal = require("termite.terminal")
  editor_win = make_editor_win()
  terminal.create()
  terminal.create()
  eq(#state3.terminals, 2, "two terminals for non-termite spy case")
  local other_buf = vim.api.nvim_create_buf(false, true)
  local other_win = vim.api.nvim_open_win(other_buf, true, {
    relative = "editor",
    width = 10,
    height = 10,
    row = 0,
    col = 0,
  })
  vim.api.nvim_set_current_win(editor_win)
  captured, restore = spy_on_build_highlighted_border()
  vim.api.nvim_set_current_win(other_win)
  restore()
  eq(#captured, 0, "non-termite window does not update borders")
  close_win(other_win)
  close_win(editor_win)
  cleanup(state3)
end

local function main()
  borders_tests()
  config_tests()
  highlights_tests()
  health_tests()
  layout_tests()
  state_tests()
  terminal_tests()
  plugin_tests()
  print(string.format("termite tests: OK (%d checks)", checks))
end

local ran, err = xpcall(main, debug.traceback)
if not ran then
  io.stderr:write("termite tests failed: " .. tostring(err) .. "\n")
  os.exit(1)
end
os.exit(0)
