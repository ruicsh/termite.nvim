-- termite.nvim
-- Shared mutable state.

---@class TermiteState
---@field terminals TermiteTerminal[]
---@field visible boolean
---@field maximized_idx integer|nil
---@field last_editor_winnr integer|nil
---@field last_focused_idx integer|nil
---@field next_count integer

---@type TermiteState
local M = {
  terminals = {}, -- Ordered list of terminal entries: { buf, win, config }.
  visible = false, -- Whether the terminal panel is currently shown.
  maximized_idx = nil, -- Index of maximized terminal, or nil if none.
  last_editor_winnr = nil, -- Window to return to when focusing editor.
  last_focused_idx = nil, -- Index of the most recently focused terminal.
  next_count = 1, -- Incrementing counter for unique terminal ids.
}

return M
