-- vimado/modes/confirm.lua — the close? mode's keytable (#595): closing more
-- than one client can't be undone, so it asks first. `enter` or the key that
-- asked (`p` of `^W C ip`, `c` of visual `^W c`) runs it; `esc` or any other
-- key backs out (vimado/modes/operate registers it single_shot). Pure.
local M = {}

-- label: the question ("close 3 clients?"); run_label: the keys' label;
-- key: the keyname that asked, nil or "Return" for enter alone; run: the
-- action, returning its undo
function M.keytable(label, run_label, key, run)
  local function entry() return { run, label = run_label, exit = true } end
  local kt = { label = label, Return = entry(), KP_Enter = entry() }
  -- Escape stays the automaton's: it cancels and leaves
  if key and key ~= "Escape" and not kt[key] then kt[key] = entry() end
  return kt
end

return M
