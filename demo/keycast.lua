-- On-screen key display for the demo recording (demo/demo.tape): only the
-- keys that invoke termite, in a bold float at bottom right. A key sequence
-- is shown when it completes a mapping whose target is termite (checked
-- against the live mappings, so it follows the recording config), when a
-- `:Termite ...` command is typed on the cmdline, or when it completes a
-- buffer-local terminal key. Navigation and prose are not shown. Loaded
-- only by demo/run.sh; not part of the plugin.

local max_width = 64
local idle_ms = 2500
local min_width = 16

local buf = vim.api.nvim_create_buf(false, true)
vim.bo[buf].bufhidden = "hide"
vim.bo[buf].buftype = "nofile"

local win ---@type number|nil
local win_tab ---@type number|nil
local text = ""
local generation = 0

---Notation for one typed key, for matching against mapping lhs text:
---printable keys as themselves, special keys in <> notation (`<C-s>`,
---`<Esc>`, `<Space>`).
---@param key string raw typed key from `vim.on_key`
---@return string
local function label(key)
  local translated = vim.fn.keytrans(key)
  -- The recording config's next key is <C-j> and its normal-mode key is
  -- <C-[>; keytrans renders those bytes as <NL> and <Esc>.
  if translated == "<NL>" then
    return "<C-j>"
  end
  if translated == "<Esc>" then
    return "<C-[>"
  end
  if translated:sub(1, 1) ~= "<" then
    return translated
  end
  -- `keytrans` renders ctrl letters upper-case; hints write them
  -- lower-case (`<C-s>`), so match that spelling.
  return (translated:gsub("^<C%-(%a)>$", function(letter)
    return "<C-" .. letter:lower() .. ">"
  end))
end

---Bold highlight for the key text, (re)defined on colorscheme change since
---loading a scheme clears custom groups.
vim.api.nvim_set_hl(0, "DemoKeycast", { bold = true })

local hl_ns = vim.api.nvim_create_namespace("demo.keycast.text")

local function render()
  local display = text
  if vim.fn.strdisplaywidth(display) > max_width then
    local tail = vim.fn.strchars(text) - (max_width - 1)
    display = "…" .. vim.fn.strcharpart(text, tail)
  end
  -- Centered on the middle of three rows, in a snug pill at least
  -- `min_width` wide: with only a few short tokens on display, bold
  -- centered text in a tight pill reads best at GIF size.
  local width = math.max(min_width, vim.fn.strdisplaywidth(display) + 2)
  local pad_total = width - vim.fn.strdisplaywidth(display)
  ---@cast pad_total integer
  local pad_left = math.floor(pad_total / 2)
  ---@cast pad_left integer
  local padded = string.rep(" ", pad_left) .. display .. string.rep(" ", pad_total - pad_left)
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "", padded, "" })
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(buf, hl_ns, 0, -1)
  vim.api.nvim_buf_set_extmark(buf, hl_ns, 1, 0, { end_col = #padded, hl_group = "DemoKeycast" })

  ---@type table<string, unknown>
  local config = {
    border = "rounded",
    col = math.max(0, vim.o.columns - width - 3),
    focusable = false,
    height = 3,
    relative = "editor",
    row = math.max(0, vim.o.lines - 6),
    style = "minimal",
    title = " keys ",
    title_pos = "left",
    width = width,
    zindex = 60,
  }
  -- A float belongs to the tabpage it was created in: after a tab switch
  -- it still exists but is hidden there, so close it and create a fresh
  -- one in the current tab.
  local tab = vim.api.nvim_get_current_tabpage()
  if win and win_tab ~= tab then
    if vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    win = nil
  end
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_set_config(win, config)
  else
    win = vim.api.nvim_open_win(buf, false, config)
    win_tab = tab
  end
end

---Clear the display once `idle_ms` passes with no keys. The generation
---counter turns each scheduled clear into a no-op when a newer key arrived.
---@param gen number generation captured when the clear was scheduled
local function clear(gen)
  if gen ~= generation then
    return
  end
  text = ""
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_close(win, true)
  end
  win = nil
  win_tab = nil
end

---Whether `value` contains the string "termite" within a small depth and
---visit budget. Used on lazy.nvim key-callback upvalues, whose `keys`
---upvalue holds the mapping spec (`rhs = "<cmd>Termite toggle<cr>"`) even
---when the installed mapping has an empty rhs and a generic description.
---@param value unknown
---@return boolean
local function contains_termite(value)
  local seen = {} ---@type table<table, boolean>
  local budget = { n = 128 }
  ---@param v unknown
  ---@param depth number
  ---@return boolean
  local function walk(v, depth)
    if type(v) == "string" then
      return v:lower():find("termite", 1, true) ~= nil
    end
    if type(v) ~= "table" or depth <= 0 or seen[v] then
      return false
    end
    seen[v] = true
    for _, item in pairs(v) do
      budget.n = budget.n - 1
      if budget.n < 0 then
        return false
      end
      if walk(item, depth - 1) then
        return true
      end
    end
    return false
  end
  return walk(value, 3)
end

---@class DemoKeymap
---@field buffer integer
---@field callback? function
---@field desc? string
---@field rhs? string

---Whether a `maparg` result is a global mapping to termite:
---by rhs, by description, or by the lazy `keys` upvalue of its callback.
---@param map DemoKeymap
---@return boolean
local function is_termite_map(map)
  if type(map) ~= "table" or next(map) == nil or map.buffer ~= 0 then
    return false
  end
  local rhs = tostring(map.rhs or "")
  if rhs:lower():find("termite", 1, true) then
    return true
  end
  local desc = tostring(map.desc or "")
  if desc:lower():find("termite", 1, true) then
    return true
  end
  local cb = map.callback
  if type(cb) == "function" then
    local i = 1
    while true do
      local ok, name, value = pcall(debug.getupvalue, cb, i)
      if not ok or not name then
        break
      end
      if name == "keys" and contains_termite(value) then
        return true
      end
      i = i + 1
    end
  end
  return false
end

---Whether a `maparg` result is a buffer-local terminal key. Every terminal
---key carries a `Termite: ...` description (terminal.lua `setup_keymaps`),
---so a buffer-local mapping with one is a termite command and its key is
---shown.
---@param map DemoKeymap
---@return boolean
local function is_termite_buf_map(map)
  local desc = map.desc or ""
  return type(map) == "table" and map.buffer == 1 and desc:sub(1, 8) == "Termite:"
end

local max_recent = 6
local recent = {} ---@type string[] notation tokens since the last completed mapping

---Append one shown token to the trail and (re)draw, restarting the idle
---clear. Tokens are separated by two spaces.
---@param token string
local function append_token(token)
  if text ~= "" then
    text = text .. "  "
  end
  text = text .. token
  generation = generation + 1
  local gen = generation
  vim.defer_fn(function()
    clear(gen)
  end, idle_ms)
  if not pcall(render) then
    win = nil
  end
end

local ns = vim.api.nvim_create_namespace("demo.keycast")
vim.on_key(function(_, typed)
  -- Keys produced by a mapping have no typed input; showing the expansion
  -- would display the mapping's rhs instead of the key that was pressed.
  if not typed or typed == "" then
    return
  end
  local mode = vim.fn.mode()

  -- A `:Termite ...` command typed on the cmdline invokes termite directly;
  -- show it whole. Other cmdline input is not a mapped key.
  if mode == "c" then
    recent = {}
    if typed == "\r" or typed == "\n" then
      local line = vim.fn.getcmdline()
      if vim.fn.getcmdtype() == ":" and (line == "Termite" or line:sub(1, 8) == "Termite ") then
        append_token(":" .. line .. "<CR>")
      end
    end
    return
  end

  -- Normal/visual/select/terminal keystrokes can complete the demo config's
  -- global termite mappings or a buffer-local terminal key.
  local eligible = mode == "n"
    or mode == "i"
    or mode == "v"
    or mode == "V"
    or mode == "\22"
    or mode == "s"
    or mode == "S"
    or mode == "t"
  if not eligible then
    recent = {}
    return
  end

  local token = label(typed)
  table.insert(recent, token)
  while #recent > max_recent do
    table.remove(recent, 1)
  end

  -- The longest suffix of recent keys that is exactly a mapping is the
  -- mapping that just fired (if any): show it when it targets termite
  -- or belongs to a terminal buffer, and clear the match either way so
  -- its keys cannot retrigger a suffix.
  local map_mode = (mode == "n" and "n") or (mode == "i" and "i") or (mode == "t" and "t") or "v"
  for len = #recent, 1, -1 do
    local candidate = table.concat(recent, "", #recent - len + 1)
    local map = vim.fn.maparg(candidate, map_mode, false, true)
    if type(map) == "table" and next(map) ~= nil then
      local shown = is_termite_map(map) or is_termite_buf_map(map)
      recent = {}
      if shown then
        append_token(candidate)
      end
      return
    end
  end
end, ns)

vim.api.nvim_create_autocmd("VimResized", {
  group = vim.api.nvim_create_augroup("demo.keycast", { clear = true }),
  callback = function()
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(render)
    end
  end,
})

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("demo.keycast.colors", { clear = true }),
  callback = function()
    vim.api.nvim_set_hl(0, "DemoKeycast", { bold = true })
  end,
})
