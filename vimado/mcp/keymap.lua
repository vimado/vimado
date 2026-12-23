-- vimado/mcp/keymap.lua — vimado's keybindings for list_keys: every awful.key
-- record (description, group: what keyhint and the palette read) with its
-- scope, and the combos bound twice in one scope. Pure: no AwesomeWM
-- requires; key objects are duck-typed ({ modifiers, key }).
local M = {}

-- modifiers + key -> "Control+Mod4+q": ignored modifiers (Lock, Mod2) dropped,
-- the rest sorted, so a key object and its awful.key record compare equal
function M.combo(mods, key, ignore)
  local skip, list = {}, {}
  for _, m in ipairs(ignore or {}) do skip[m] = true end
  for _, m in ipairs(mods or {}) do
    if not skip[m] then list[#list + 1] = m end
  end
  table.sort(list)
  list[#list + 1] = key
  return table.concat(list, "+")
end

local function set_of(objs, ignore)
  local set = {}
  for _, k in ipairs(objs or {}) do set[M.combo(k.modifiers, k.key, ignore)] = true end
  return set
end

-- hotkeys: awful.key.hotkeys ({ mod, key, description?, group? }); global:
-- root.keys(); client: the clientkeys a rule hands out; ignore:
-- awful.key.ignore_modifiers. A record in neither set is "other" (a binding
-- built but never installed); a combo installed in both is "both" (key
-- objects don't say which record they came from) and always a conflict,
-- scope "global+client": X activates the grab nearest the root, so the global
-- binding wins and the client one never fires.
-- modal: vimado/bindings' installed list (ADR 0014) or nil; a record it
-- exported gains modal = { mode, keys } (the mode keys of the same action).
-- -> { keys = { { combo, mods, key, description, group, scope, modal? } },
--      conflicts = { { scope, combo, descriptions } } }
function M.list(hotkeys, global, client, ignore, modal)
  local reach = {}
  for _, b in ipairs(modal or {}) do
    reach[M.combo(b.mods, b.key, ignore) .. "\0" .. tostring(b.description)] = { mode = b.mode, keys = b.keys }
  end
  local g, c = set_of(global, ignore), set_of(client, ignore)
  local keys, by = {}, {}
  for _, hk in ipairs(hotkeys or {}) do
    local combo = M.combo(hk.mod, hk.key, ignore)
    local scope = g[combo] and c[combo] and "both" or g[combo] and "global"
      or c[combo] and "client" or "other"
    keys[#keys + 1] = { combo = combo, mods = hk.mod or {}, key = hk.key,
                        description = hk.description, group = hk.group, scope = scope,
                        modal = reach[combo .. "\0" .. tostring(hk.description)] }
    if scope ~= "other" then
      local cscope = scope == "both" and "global+client" or scope
      local id = cscope .. " " .. combo
      by[id] = by[id] or { scope = cscope, combo = combo, descriptions = {} }
      table.insert(by[id].descriptions, hk.description or "?")
    end
  end
  local conflicts = {}
  for _, e in pairs(by) do
    if #e.descriptions > 1 or e.scope == "global+client" then conflicts[#conflicts + 1] = e end
  end
  table.sort(conflicts, function(a, b) return a.scope .. a.combo < b.scope .. b.combo end)
  return { keys = keys, conflicts = conflicts }
end

-- ── send_keys (dev tier) ────────────────────────────────────────────────
-- send_keys runs a binding's callbacks, never X input: nothing it does can
-- reach an application or a keygrabber (a password field, rofi, a prompt).
-- It runs only what this allow-list names, by description (a Lua pattern):
--   view:  changes what is shown (tags, layout, screen focus, the bars)
--   focus: acts on the focused window or picks another one; only while a
--          spawn_test_client window has focus (close would be kill_window)
-- Every vimado binding needs a decision here or in SEND_REFUSED:
-- spec/mcp/keymap_spec.lua reads the keytables' globals (vimado/bindings.lua,
-- ADR 0016: a prefix global is group modal, refused: it needs the grabber)
-- and vimado AI's source, and fails on one without.
M.SEND = {
  -- the lines (ADR 0015, 0016): mod+j / k, {n}G, the line keys
  ["^line down$"] = "view", ["^line up$"] = "view", ["^last line %(n: line n%)$"] = "view",
  ["^next empty line$"] = "view", ["^previous empty line$"] = "view",
  ["^view tag %d+$"] = "view", ["^view tag %d+ alongside$"] = "view", ["^view last tag$"] = "view",
  ["^next layout$"] = "view", ["^prev layout$"] = "view",
  -- the cursor over the clients (ADR 0012)
  ["^next client$"] = "focus", ["^previous client$"] = "focus", ["^first client$"] = "focus",
  ["^last client$"] = "focus", ["^end of line$"] = "focus", ["^previous client, across lines$"] = "focus",
  ["^previous of this class$"] = "focus", ["^repeat find, reversed$"] = "focus",
  ["^next match$"] = "focus", ["^previous match$"] = "focus",
  ["^jump back$"] = "focus", ["^jump forward$"] = "focus", ["^focus previous client$"] = "focus",
  ["^move to tag %d+$"] = "focus",
  -- the float layer (#736): the focused floating client's geometry
  ["^move floating %a+$"] = "focus", ["^resize floating %a+$"] = "focus",
}
-- refused on purpose, by group or description (anything else unlisted is
-- refused too, as "no send_keys decision")
M.SEND_REFUSED = {
  launcher = "starts programs (the danger tier's spawn)",
  media = "changes the host's volume or brightness, or runs screenshot_cmd",
  ["vimado ai"] = "opens vimado AI's chat prompt",
  modal = "enters a modal mode, whose keygrabber send_keys can't reach",
  ["user action"] = "runs the user's own code (keys / mode_keys actions, #288)",
}
M.SEND_REFUSED_DESC = {
  -- the changes (#191): they move clients between lines and registers, and
  -- undo / . may touch any client, not just the test one
  ["cut client"] = "a change: moves a client into a register",
  ["put after"] = "a change: moves register clients", ["put before"] = "a change: moves register clients",
  ["join lines"] = "a change: moves clients between lines",
  ["undo"] = "undoes a change, which may move any client",
  ["repeat last change"] = "repeats a change, which may move any client",
  ["search clients"] = "opens the palette's own keygrabber",
  ["quit awesome"] = "ends the session (use vimado_restart)",
  ["restart awesome"] = "restarts the session (use vimado_restart)",
  ["freeze or thaw client"] = "SIGSTOPs a process (not a view or a window action: a stopped app stays stopped)",
}

-- binding (description, group) -> "view" | "focus", or nil and why not
function M.send_kind(description, group)
  local why = M.SEND_REFUSED[group] or M.SEND_REFUSED_DESC[description]
  if why then return nil, why end
  for pat, kind in pairs(M.SEND) do
    if tostring(description):match(pat) then return kind end
  end
  return nil, "has no send_keys decision (vimado.mcp.keymap SEND)"
end

-- "Mod4+Shift+q" (as list_keys prints it, modifiers in any order) -> the
-- normalised combo, or nil and an error
function M.parse(s, ignore)
  local parts = {}
  for p in tostring(s):gmatch("[^+]+") do parts[#parts + 1] = p end
  if #parts == 0 or tostring(s):find("++", 1, true) or tostring(s):sub(-1) == "+" then
    return nil, ("'%s' is not a combo like Mod4+Shift+q"):format(tostring(s))
  end
  local key = table.remove(parts)
  return M.combo(parts, key, ignore)
end

-- every installed hotkeys record for a normalised combo (list's scope
-- rules), and whether list() reports the combo as a conflict
function M.find(hotkeys, combo, global, client, ignore)
  local listed = M.list(hotkeys, global, client, ignore)
  local recs = {}
  for _, k in ipairs(listed.keys) do
    if k.combo == combo and k.scope ~= "other" then recs[#recs + 1] = k end
  end
  local conflict = false
  for _, c in ipairs(listed.conflicts) do conflict = conflict or c.combo == combo end
  return recs, conflict
end

-- nil if send_keys may run the binding behind `recs` (find's records), else
-- why not. A combo bound twice, or one whose any record is refused, is
-- refused whole: which callback runs isn't up to the agent.
-- test_focus: the focused client is one spawn_test_client started
function M.send_refusal(combo, recs, conflict, test_focus)
  if #recs == 0 then return ("no binding %s (see list_keys)"):format(combo) end
  if conflict then return ("%s is bound twice (list_keys conflicts)"):format(combo) end
  for _, rec in ipairs(recs) do
    local kind, why = M.send_kind(rec.description, rec.group)
    if not kind then return ("%s (%s) %s"):format(combo, rec.description or "?", why) end
    if (kind == "focus" or rec.scope == "client") and not test_focus then
      return ("%s (%s) acts on the focused window: only on a spawn_test_client window")
        :format(combo, rec.description or "?")
    end
  end
end

return M
