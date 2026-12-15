-- vimado/mcp/modalstate.lua — the modal layer's state for vimado_state (#163).
-- Pure: vimado.modes.info() holds the current keytable, which holds functions,
-- so it goes out as vimado.modal.help's rows. Read tier, no key injection.
local luacompat = require("vimado.luacompat")
local M = {}

-- the installed bindings (vimado.bindings.installed) by mode + key path
local function by_path(installed)
  local out = {}
  for _, b in ipairs(installed or {}) do
    out[(b.mode or "") .. "\0" .. table.concat(b.keys or {}, "\0")] = b.combo
  end
  return out
end

-- info: vimado.modes.info() (nil when no mode runs); help: vimado.modal.help;
-- installed: vimado.bindings.installed (what the `keys` knob left bound)
-- -> nil, or { mode, mode_label, label, pending, count, keys, once, help }.
-- A help row's global is the combo actually bound for it (`keys` may have
-- moved or dropped the keytable's), or absent.
function M.project(info, help, installed)
  if not info then return nil end
  local rows = info.table and help(info.table) or {}
  local combos = by_path(installed)
  for _, r in ipairs(rows) do
    local path = { luacompat.unpack(info.keys or {}) }
    path[#path + 1] = r.key
    r.global = combos[(info.mode or "") .. "\0" .. table.concat(path, "\0")]
  end
  return {
    mode = info.mode,
    mode_label = info.mode_label,  -- the root keytable's label
    label = info.label,            -- the current table's (a sub-state's)
    pending = info.pending,        -- "3g": the count and keys typed so far
    count = info.count,
    keys = info.keys,
    once = info.once or false,     -- a one-shot from a global (ADR 0016): back to insert after
    help = rows,
  }
end

return M
