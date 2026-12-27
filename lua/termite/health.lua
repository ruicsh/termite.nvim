-- termite.nvim
-- `:checkhealth termite` — report the Neovim version and pieces termite
-- needs: a shell to run in each terminal buffer.
local M = {}

local MIN_NVIM = "0.7"

-- Health API used to be `report_*`; keep working on both shapes.
---@return table
local function reporter()
  local h = vim.health or require("health")
  return {
    start = h.start or h.report_start,
    ok = h.ok or h.report_ok,
    warn = h.warn or h.report_warn,
    error = h.error or h.report_error,
    info = h.info or h.report_info,
  }
end

---@param out table
local function nvim_check(out)
  out.start("Neovim")
  if vim.fn.has("nvim-" .. MIN_NVIM) == 1 then
    out.ok("Neovim >= " .. MIN_NVIM)
  else
    out.error("Neovim >= " .. MIN_NVIM .. " is required", {
      "termite.nvim uses APIs added in " .. MIN_NVIM .. "; upgrade Neovim.",
    })
  end
end

---Whether `shell` (possibly with arguments, e.g. `bash -l`) names an
---executable: check only its first token.
---@param shell string
---@return boolean
local function shell_executable(shell)
  local trimmed = shell:gsub("^%s+", "")
  local first = trimmed:sub(1, 1)
  local exe
  if first == '"' or first == "'" then
    local closing = trimmed:find(first, 2, true)
    exe = closing and trimmed:sub(2, closing - 1) or trimmed:sub(2)
  else
    exe = trimmed:match("^%S+") or trimmed
  end
  return vim.fn.executable(exe) == 1
end

---@param out table
local function shell_check(out)
  out.start("shell")
  local config = require("termite.config")
  local shell = config.values.shell or vim.o.shell
  if shell and shell_executable(shell) then
    out.ok(string.format("shell found: %s", shell))
  else
    out.error(string.format("shell %q not found in PATH", shell or "?"), {
      "Set `shell` in termite's setup() to an executable shell, or fix `vim.o.shell`.",
    })
  end
end

---@param out table
local function setup_check(out)
  out.start("setup")
  local config = require("termite.config")
  out.ok(
    string.format(
      "termite configured: position=%s, border=%s, width=%s, height=%s",
      config.values.position,
      config.values.border,
      config.values.width,
      config.values.height
    )
  )
end

---Entry point for `:checkhealth termite`.
---@param out? table health reporter; tests pass a stub
function M.check(out)
  out = out or reporter()
  nvim_check(out)
  shell_check(out)
  setup_check(out)
end

return M
