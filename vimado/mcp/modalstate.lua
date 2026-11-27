-- vimado/mcp/modalstate.lua — the modal layer's state for vimado_state (#163).
-- Pure: vimado.modes.info() holds the current keytable, which holds functions,
-- so it goes out as vimado.modal.help's rows. Read tier, no key injection.
local M = {}

-- info: vimado.modes.info() (nil when no mode runs); help: vimado.modal.help
-- -> nil, or { mode, mode_label, label, pending, count, keys, help }
function M.project(info, help)
  if not info then return nil end
  return {
    mode = info.mode,
    mode_label = info.mode_label,  -- the root keytable's label
    label = info.label,            -- the current table's (a sub-state's)
    pending = info.pending,        -- "3g": the count and keys typed so far
    count = info.count,
    keys = info.keys,
    help = info.table and help(info.table) or {},
  }
end

return M
