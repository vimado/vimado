-- vimado/bindings.lua — the global keys, derived from the mode keytables
-- (ADR 0014, 0016). mod+<key> does what <key> does in normal mode: every
-- root key of the normal keytable is a global (derived), run by feeding its
-- key to normal mode (vimado/modes.lua run_once; a prefix such as ^W opens its
-- sub-state for one command). An entry (vimado/modal spec form) may set:
--   global = false            no global (i: nothing to do from insert)
--   global = "mod+w"          an exception: this combo instead (a sub-state
--                             may set it too: ^W is mod+w)
--   group, description        the hotkeys popup group; the binding's id
--                             (default the label; a prefix's "<label> keys")
-- The globals a key can't derive (digits are counts) are key paths a part
-- declares (vimado/modes/normal.lua globals(): mod+n is {n}G). Another mode's
-- entry with a string global (media's XF86 and Print keys) runs directly.
-- global: X modifier names + a keysym, `mod` standing for modkey. Ids are the
-- awful.key descriptions send_keys, the palette and list_keys key on.
-- Pure: no AwesomeWM requires (vimado/init.lua makes the awful.keys).
local luacompat = require("vimado.luacompat")
local utf8 = luacompat.utf8
local settings = require("vimado.settings")
local keymap = require("vimado.mcp.keymap")
local modal = require("vimado.modal")

local M = {}

-- the bindings vimado/init.lua installed (derive's list), for list_keys; nil before
M.installed = nil

-- desktop scroll (root buttons 4 / 5) -> the normal-mode key path it runs, as
-- a global would (#269). Down is the next line, as down the document (ADR
-- 0012); vanilla awesome views the next tag on scroll up.
M.ROOT_SCROLL = { [4] = { "k" }, [5] = { "j" } }

local RESERVED = { label = true, timeout = true, single_shot = true, patterns = true,
                   after = true, after_timeout = true, global = true, doc = true, row = true }

-- a one-character key's base keysym and whether it is shifted, on a US
-- layout. A shifted symbol is Shift + its unshifted key (":" is
-- Shift+semicolon), not its own keysym: awesome 4.3 matches a root key against
-- the keycode's first keysym (event.c, column 0), so mod+Shift+colon never
-- fires from insert. Other layouts may put the symbol elsewhere: the global
-- follows the US key. The shifted digit row keeps its own keysyms (no global).
M.PUNCT = {
  [":"] = { "semicolon", true }, [";"] = { "semicolon" }, ["/"] = { "slash" }, ["?"] = { "slash", true },
  ["."] = { "period" }, [","] = { "comma" }, ["'"] = { "apostrophe" }, ["`"] = { "grave" },
  ['"'] = { "apostrophe", true }, ["$"] = { "dollar", true }, ["#"] = { "numbersign", true },
  ["*"] = { "asterisk", true }, ["{"] = { "bracketleft", true }, ["}"] = { "bracketright", true },
  [">"] = { "period", true }, ["<"] = { "comma", true }, ["["] = { "bracketleft" },
  ["]"] = { "bracketright" }, ["="] = { "equal" }, ["+"] = { "equal", true }, ["-"] = { "minus" },
  ["\\"] = { "backslash" }, ["|"] = { "backslash", true }, ["!"] = { "exclam", true }, ["@"] = { "at", true },
  ["%"] = { "percent", true }, ["^"] = { "asciicircum", true }, ["&"] = { "ampersand", true },
  ["("] = { "parenleft", true }, [")"] = { "parenright", true }, ["_"] = { "minus", true },
  ["~"] = { "grave", true },
}

-- a normal-mode keyname -> its derived global "mod+...", or nil when it has
-- none: "G" -> "mod+Shift+g", ":" -> "mod+Shift+semicolon", "Control+o" ->
-- "mod+Control+o", "Shift+space" -> "mod+Shift+space"
-- The shifted digit row (US: ! @ # $ ...) gives none: mod+shift+digit is
-- the tag-move keycode global (ADR 0016), the same physical keys.
local DIGIT_ROW = { ["!"] = true, ["@"] = true, ["#"] = true, ["$"] = true, ["%"] = true,
                    ["^"] = true, ["&"] = true, ["*"] = true, ["("] = true, [")"] = true }
function M.global_of(name)
  local mods, key = modal.split(name)
  if DIGIT_ROW[key] then return nil end
  local shift = false
  for _, m in ipairs(mods) do shift = shift or m == "Shift" end
  if utf8.len(key) == 1 then
    if key:match("^%u$") then
      key = key:lower()
      if not shift then mods[#mods + 1] = "Shift" end
    elseif not key:match("^[%l%d]$") then
      local p = M.PUNCT[key]
      if not p then return nil end
      key = p[1]
      if p[2] and not shift then mods[#mods + 1] = "Shift" end
    end
  end
  local parts = { "mod" }
  for _, m in ipairs(mods) do parts[#parts + 1] = m end
  parts[#parts + 1] = key
  return table.concat(parts, "+")
end

-- the sub-states user_merge made (a field on them would read as a key)
local user_subs = setmetatable({}, { __mode = "k" })

local function is_spec(e) return type(e) == "table" and type(e[1]) == "function" end
local function is_sub(e)
  return type(e) == "table" and not is_spec(e) and e.press == nil and e.release == nil
end

local function sorted(t)
  local keys = {}
  for k in pairs(t) do if not RESERVED[k] then keys[#keys + 1] = k end end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end

-- every entry of keytable kt that carries a global, sub-states included, in
-- key order: { { id, global, fn, group, client, exit, mode, keys }, ... }.
-- keys: the mode keys that reach the entry from the mode's root. A sub-state
-- that points back up is walked once per path.
function M.collect(kt, mode)
  local out = {}
  local function walk(t, path, seen)
    for _, k in ipairs(sorted(t)) do
      local e = t[k]
      local keys = { luacompat.unpack(path) }
      keys[#keys + 1] = k
      if is_spec(e) and type(e.global) == "string" then
        out[#out + 1] = { id = e.description or e.label, global = e.global, fn = e[1], group = e.group,
                          client = e.client or false, exit = e.exit or false, mode = mode, keys = keys,
                          user_action = e.user_action, doc = e.doc, row = e.row }
      elseif is_sub(e) and not seen[e] then
        seen[e] = true
        walk(e, keys, seen)
        seen[e] = nil
      end
    end
  end
  walk(kt, {}, { [kt] = true })
  return out
end

-- the normal keytable's root keys -> their derived globals, in key order:
-- { { id, global, keys, fn, group, client, exit, mode, prefix }, ... }. A leaf's
-- fn is its action; a prefix (a sub-state) has none: it needs the mode
-- (vimado/modes.lua run_once), so it is group "modal".
function M.derived(kt)
  local out = {}
  for _, k in ipairs(sorted(kt)) do
    local e = kt[k]
    if type(e) == "function" then e = { e } end
    if type(e) == "table" and e.global ~= false then
      local global = type(e.global) == "string" and e.global or M.global_of(k)
      if global and is_spec(e) then
        out[#out + 1] = { id = e.description or e.label or k, global = global, fn = e[1],
                          group = e.group or "normal", client = e.client or false,
                          exit = e.exit or false, mode = "normal", keys = { k }, prefix = false,
                          user_action = e.user_action }
      elseif global and is_sub(e) then
        out[#out + 1] = { id = (e.label or k) .. " keys", global = global, group = "modal",
                          client = false, exit = false, mode = "normal", keys = { k }, prefix = true,
                          user_action = user_subs[e] }
      end
    end
  end
  return out
end

-- the key-path globals (vimado/modes/normal.lua globals()) -> entries
function M.paths(list)
  local out = {}
  for _, g in ipairs(list) do
    out[#out + 1] = { id = g.id, global = g.global, group = g.group or "normal", client = false,
                      exit = false, mode = g.mode or "normal", fn = g.fn, keys = g.keys, prefix = false,
                      path = true, user = g.user, user_action = g.user_action, doc = g.doc, row = g.row }
  end
  return out
end

-- feed key path keys to state st key by key, stopping after the key whose
-- action enters another mode (enters=, #269). A path is one action: a key
-- that does nothing, keys after the action or after the mode exits are an
-- error, never dropped (review #273). A count before the mode key goes on
-- to the mode. -> state, actions, the mode it enters (or nil), the keys left
-- for that mode, the error ("no action at 'x'") or nil, the mode key's index
function M.feed_path(st, keys)
  local all = {}
  local function at(i) return "'" .. table.concat(keys, " ", 1, i) .. "'" end
  for i, name in ipairs(keys) do
    if not st.active then return st, all, nil, {}, "keys after the action at " .. at(i - 1) end
    local acts
    st, acts = modal.feed_keys(st, { name })
    local fired, enters, count = false, nil, nil
    for _, a in ipairs(acts) do
      all[#all + 1] = a
      if a.kind ~= "exit" then fired = true end
      if a.ctx and a.ctx.enters then enters, count = a.ctx.enters, a.ctx.count end
    end
    if enters then
      local rest = { luacompat.unpack(keys, i + 1) }
      if count and #rest > 0 then
        local digits = {}
        for d in tostring(count):gmatch("%d") do digits[#digits + 1] = d end
        table.move(rest, 1, #rest, #digits + 1)
        table.move(digits, 1, #digits, 1, rest)
      end
      return st, all, enters, rest, nil, i
    end
    if fired and i < #keys then return st, all, nil, {}, "keys after the action at " .. at(i) end
    if not fired and st.active and modal.pending(st) == "" then
      return st, all, nil, {}, "no action at " .. at(i)
    end
  end
  return st, all, nil, {}
end

-- the actions' label, when one runs: whether a path ends on an action
local function leaf_label(acts)
  local leaf, label = false, nil
  for _, a in ipairs(acts) do
    if a.kind ~= "exit" then leaf, label = true, a.ctx and a.ctx.label or label end
  end
  return leaf, label
end

-- the `keys` knob split (review #241): a combo -> a key path of normal mode
-- (["mod+F1"] = { "Z", "s" }) is a global of its own, so an action inside a
-- sub-state gets a combo, with or without the modal layer. -> paths (for
-- M.entries), the id overrides left (for derive), warnings. A path that ends
-- on an action takes its label as id; one that stops on a prefix is group
-- "modal" (it needs the modes); one that binds nothing is skipped, warned.
-- A path that goes on past a key entering a mode (z y: client mode's
-- fullscreen) follows into that mode's keytable in modes ({ client = kt }):
-- its global runs the action there, without entering the mode (#269). A mode
-- not in modes (visual, pointer: their keys need the mode's state) is warned.
-- A path is one action, so anything else it holds is warned (M.feed_path).
function M.user_paths(normal_kt, keys, modes)
  local paths, ids, warnings = {}, {}, {}
  local combos = {}
  for k, v in pairs(keys or {}) do
    -- an action (v.run, #288) is M.user_actions'
    if type(v) == "table" then
      if v.run == nil then combos[#combos + 1] = k end
    else
      ids[k] = v
    end
  end
  table.sort(combos)
  for _, combo in ipairs(combos) do
    local path = keys[combo]
    local shown = table.concat(path, " ")
    local st, acts, enters, rest, err, into_i = M.feed_path(modal.start(normal_kt), path)
    local function warn(why, mode)
      warnings[#warnings + 1] = ("keys: %s: %s in %s mode; not bound"):format(combo, why, mode)
    end
    if err then
      warn(err, "normal")
    elseif enters and #rest > 0 then
      local mkt = (modes or {})[enters]
      local into = table.concat(path, " ", 1, into_i)
      if not mkt then
        warnings[#warnings + 1] = ("keys: %s: '%s' enters %s mode, which a key path can't follow; not bound")
          :format(combo, into, enters)
      else
        local _, macts, menters, _, merr = M.feed_path(modal.start(mkt), rest)
        local leaf, label = leaf_label(macts)
        if merr then
          warn(merr, enters)
        elseif menters then
          warn("a path follows one mode only, not on into " .. menters, enters)
        elseif not leaf then
          warn("no action at '" .. table.concat(rest, " ") .. "'", enters)
        else
          paths[#paths + 1] = { id = label or shown, global = combo, keys = rest, group = "user", mode = enters,
                                fn = function(ctx) M.direct(mkt, rest, ctx) end, user = true }
        end
      end
    else
      local leaf, label = leaf_label(acts)
      if leaf then
        paths[#paths + 1] = { id = label or shown, global = combo, keys = path, group = "user", user = true }
      elseif st.active and modal.pending(st) ~= "" then
        paths[#paths + 1] = { id = shown .. " keys", global = combo, keys = path, group = "modal", user = true }
      else
        warn("no action at '" .. shown .. "'", "normal")
      end
    end
  end
  return paths, ids, warnings
end

-- ── user actions (#288) ──────────────────────────────────────────────────
-- An action { label, run } (vimado/settings.lua check_action) runs through
-- runner(action, ctx) (vimado/userkeys.lua: client, screen, spawn, toasts).

-- action -> a keytable spec. Its return is dropped: user code never lands on
-- the undo stack (vimado/modal record).
local function user_spec(v, runner)
  return { function(ctx) runner(v, ctx) end, label = v.label, global = v.global, group = "user action",
           user_action = true, exit = v.exit }
end

-- the `keys` actions (["mod+F12"] = { label, run }) -> key-path entries
-- (M.paths) of their own mode "user": the global runs fn directly
function M.user_actions(keys, runner)
  local combos = {}
  for k, v in pairs(keys or {}) do
    if type(v) == "table" and v.run ~= nil then combos[#combos + 1] = k end
  end
  table.sort(combos)
  local out = {}
  for _, combo in ipairs(combos) do
    local v = keys[combo]
    out[#out + 1] = { id = v.label, global = combo, keys = {}, group = "user action", mode = "user", user = true,
                      user_action = true, fn = function(ctx) runner(v, ctx) end }
  end
  return out
end

-- the key a pattern or `*` of table t takes over, or nil
local function pattern_owner(t, k)
  for _, item in ipairs(t.patterns or {}) do
    if k:match("^" .. item[1] .. "$") then return item.label or (type(item[2]) == "table" and item[2].label) or k end
  end
  if t["*"] ~= nil then return type(t["*"]) == "table" and t["*"].label or "*" end
end

-- strict merge of a user mode_keys fragment into keytable kt (ADR 0016: one
-- action, one key). A key vimado binds (or a pattern / `*` would take, or one
-- in `reserved`, or a normal-root digit: a count) is skipped, never
-- overridden. Into a sub-state of vimado's the user's keys merge; its label
-- and global stay vimado's. prefix: the knob the messages name (default
-- "mode_keys.<mode>"; a user mode's keys, #656). -> the skipped keys' messages, in key order
function M.user_merge(kt, frag, mode, runner, reserved, prefix)
  reserved = reserved or {}
  prefix = prefix or ("mode_keys." .. mode)
  local errors = {}
  local function walk(into, from, path)
    local keys = {}
    for k in pairs(from) do if k ~= "label" and k ~= "global" then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local v, p = from[k], { luacompat.unpack(path) }
      p[#p + 1] = k
      local shown, have = table.concat(p, " "), into[k]
      local function skip(why)
        errors[#errors + 1] = ("%s: %s %s; not bound"):format(prefix, shown, why)
      end
      if reserved[k] then
        skip("is kept by every mode")
      elseif mode == "normal" and #path == 0 and k:match("^[1-9]$") then
        skip("is a count in normal mode")
      elseif have == nil and pattern_owner(into, k) then
        skip(("is vimado's (%s)"):format(pattern_owner(into, k)))
      elseif have == nil then
        if v.run ~= nil then
          into[k] = user_spec(v, runner)
        else
          local sub = { label = v.label, global = v.global }
          user_subs[sub] = true
          walk(sub, v, p)
          -- every key of it skipped: leave no empty prefix behind
          for kk in pairs(sub) do if kk ~= "label" and kk ~= "global" then into[k] = sub; break end end
        end
      elseif v.run == nil and is_sub(have) then
        walk(have, v, p)
      else
        local label = type(have) == "table" and have.label
        skip(label and ("is vimado's (%s)"):format(label) or "is vimado's")
      end
    end
  end
  walk(kt, frag, {})
  return errors
end

-- every global: the normal keytable's derived ones, the key paths, and each
-- other mode's string-global entries. extras: { { keytable, mode }, ... }
function M.entries(normal_kt, paths, extras)
  local out = M.derived(normal_kt)
  for _, e in ipairs(M.paths(paths or {})) do out[#out + 1] = e end
  for _, x in ipairs(extras or {}) do
    for _, e in ipairs(M.collect(x[1], x[2])) do out[#out + 1] = e end
  end
  return out
end

-- run a key path in keytable kt without a mode (no grab): feed it to a
-- fresh state and run what it fires. For a path that ends on an action
-- (modal = false, a direct global); ctx fields (client) join each action's.
-- undo: the stack the last call returned, so mod+u undoes across presses.
-- -> the last action's return value, the undo stack to pass next time
function M.direct(kt, keys, ctx, undo)
  local st, acts = modal.feed_keys(modal.start(kt, { undo = undo }), keys)
  local ret
  for _, a in ipairs(acts) do
    if a.kind == "undo" then
      a.fn()
    elseif a.kind == "run" then
      local c = {}
      for k, v in pairs(a.ctx) do c[k] = v end
      for k, v in pairs(ctx or {}) do if c[k] == nil then c[k] = v end end
      ret = a.fn(c)
      st = modal.record(st, ret)
    end
  end
  return ret, st.undo
end

-- "mod+Shift+j", "Mod4" -> { "Mod4", "Shift" }, "j"; nil, why for a bad combo
function M.resolve(global, modkey) return settings.key_combo(global, modkey) end

-- the tag keys bind keycodes "#10".."#19": read them as the digit row they
-- are on QWERTY-family layouts (on others, AZERTY, a clash can slip through)
function M.keysym(key)
  local code = tonumber(key:match("^#(%d+)$"))
  if code and code >= 10 and code <= 19 then return tostring((code - 9) % 10) end
  return key
end

-- collected entries -> bindings, warnings. opts: modkey, keys (the user's
-- `keys` knob: id -> combo | false), modal (false drops group "modal": the
-- mode entries), ignore (awful.key.ignore_modifiers).
-- A binding: the entry plus description, mods, key, combo (keymap.combo,
-- keysym-folded). A combo taken already (in its scope, or across global and
-- client: X fires the global one) skips the later binding with a warning.
-- The ids the user overrode go first, so an override beats a default and the
-- warning names the default that lost; user actions (#288) go last.
function M.derive(entries, opts)
  opts = opts or {}
  local over = opts.keys or {}
  local out, warnings, taken, known, mine = {}, {}, {}, {}, {}
  -- a user action's warning also goes to `mine` (vimado/init.lua toasts them, #288)
  local function warn(e, w)
    warnings[#warnings + 1] = w
    if e.user_action then mine[#mine + 1] = w end
  end
  local ordered = {}
  -- a user path is its combo: an id override names a keytable global, even
  -- when the path runs the same action under the same label (#269)
  local function ov(e) if not e.user then return over[e.id] end end
  -- a user action goes last: it never takes a combo from vimado's (#288)
  for _, e in ipairs(entries) do if ov(e) ~= nil then ordered[#ordered + 1] = e end end
  for _, e in ipairs(entries) do if ov(e) == nil and not e.user_action then ordered[#ordered + 1] = e end end
  for _, e in ipairs(entries) do if ov(e) == nil and e.user_action then ordered[#ordered + 1] = e end end
  for _, e in ipairs(ordered) do
    -- a user path is no keytable global: an override of its id is unknown
    if not e.user then known[e.id] = true end
    local global = e.global
    if ov(e) ~= nil then global = ov(e) end
    if global and (opts.modal or e.group ~= "modal") then
      local mods, key = M.resolve(global, opts.modkey or "Mod4")
      if not mods then
        warn(e, ("keys: %s: '%s' %s"):format(e.id, tostring(global), key))
      else
        local combo = keymap.combo(mods, M.keysym(key), opts.ignore)
        if taken[combo] then
          warn(e, ("keys: %s: %s is bound already (%s); not bound"):format(e.id, global, taken[combo]))
        else
          taken[combo] = e.id
          local b = {}
          for k, v in pairs(e) do b[k] = v end
          b.description, b.mods, b.key, b.combo = e.id, mods, key, combo
          out[#out + 1] = b
        end
      end
    end
  end
  local unknown = {}
  for id in pairs(over) do if not known[id] then unknown[#unknown + 1] = id end end
  table.sort(unknown)
  for _, id in ipairs(unknown) do
    warnings[#warnings + 1] = ("keys: no action '%s' (an awful.key description, see Zs)"):format(id)
  end
  return out, warnings, mine
end

-- the digit row: awesome's tag keys bind keycodes #10..#19 (1..9, 0), so
-- outside a mode mod+[shift+]digit follows the physical key on any layout.
-- awful.keygrabber (4.3) reports keysyms, never keycodes, so inside a mode
-- the key is read back from what the live keymap puts on those keycodes
-- (#214): de shift+3 is "§", fr's unshifted 1 is "&" and its shifted one "1".
-- With NumLock on, a keypad digit arrives as the bare digit, the same string
-- as the top row's: it still passes through as mod+digit (#215).
M.DIGIT_CODES = { 10, 11, 12, 13, 14, 15, 16, 17, 18, 19 }

-- { [keycode] = { sym, ... } } (the strings the keygrabber may report for
-- each digit-row key in the active group, unshifted and shifted) -> fold:
-- { [sym] = digit }. A sym on two keys keeps the lower keycode's digit.
function M.digit_fold(syms)
  local fold = {}
  for _, code in ipairs(M.DIGIT_CODES) do
    local d = M.keysym("#" .. code)
    for _, s in ipairs(syms[code] or {}) do
      if s ~= "" and fold[s] == nil then fold[s] = d end
    end
  end
  return fold
end

-- the fold on a US layout: the runtime's fallback when the keymap can't be
-- read (no Gdk 3 typelib)
M.US_FOLD = M.digit_fold({ [10] = { "1", "!" }, [11] = { "2", "@" }, [12] = { "3", "#" },
  [13] = { "4", "$" }, [14] = { "5", "%" }, [15] = { "6", "^" }, [16] = { "7", "&" },
  [17] = { "8", "*" }, [18] = { "9", "(" }, [19] = { "0", ")" } })

-- a combo -> the combo awesome 4.3 can match on the live layout (#344).
-- awesome matches a root key against its keycode's first keysym (event.c,
-- column 0), so a keysym on a shifted level never fires by name: de types
-- ";" as shift+comma, and mod+semicolon has to be bound as mod+Shift+comma.
-- at: where the live keymap puts the keysym, { { level = 0|1, base = the
-- key's unshifted keysym }, ... } (the first shifted one wins). Unchanged
-- when a key types it unshifted, or the keymap doesn't have it (nil, empty).
function M.level_combo(mods, key, at)
  local shifted
  for _, e in ipairs(at or {}) do
    if e.level == 0 then return mods, key end
    if e.level == 1 and e.base and not shifted then shifted = e.base end
  end
  if not shifted then return mods, key end
  local out, has = {}, false
  for i, m in ipairs(mods) do out[i] = m; has = has or m == "Shift" end
  if not has then out[#out + 1] = "Shift" end
  return out, shifted
end

-- a shifted symbol's keysym name -> its US base key, as PUNCT derives it
local SHIFTED_NAMES = { colon = "semicolon", quotedbl = "apostrophe", question = "slash",
  braceleft = "bracketleft", braceright = "bracketright", greater = "period", less = "comma",
  plus = "equal", bar = "backslash", underscore = "minus", asciitilde = "grave" }

-- the US character Shift types on a base punctuation key's keysym
local SHIFT_CHAR = {}
for name, base in pairs(SHIFTED_NAMES) do
  for char, p in pairs(M.PUNCT) do
    if p[2] and p[1] == base then SHIFT_CHAR[base] = char; SHIFT_CHAR[name] = char end
  end
end

-- a combo as it is read, not bound: Shift with a punctuation key is the
-- character they type, without the Shift ({ "Mod4", "Shift" }, "semicolon" ->
-- { "Mod4" }, ":"). shifted(keysym) -> that character on the user's layout, or
-- nil (the US one stands in). Anything else comes back as given.
function M.typed(mods, key, shifted)
  local base = M.PUNCT[key] and M.PUNCT[key][1] or key
  local us = SHIFT_CHAR[base]
  if not us then return mods, key end
  local out = {}
  for _, m in ipairs(mods) do if m ~= "Shift" then out[#out + 1] = m end end
  if #out == #mods then return mods, key end
  return out, shifted and shifted(base) or us
end

-- a keygrabber press (mods, key) -> the combo derive() keys bindings by:
-- Shift+J is Shift+j, " " is space
function M.grabbed(mods, key, ignore)
  if key == " " then key = "space" end
  if M.PUNCT[key] then key = M.PUNCT[key][1] end
  key = SHIFTED_NAMES[key] or key
  if utf8.len(key) == 1 then key = key:lower() end
  return keymap.combo(mods, key, ignore)
end

-- the binding a keygrabber press runs from index, or nil. A digit-row key
-- (fold: digit_fold's table) is its digit first, as the keycode-bound tag
-- keys take it outside a mode; a combo no digit global binds (fr mod+Control+&
-- with no mod+Control+1) falls back to the keysym.
function M.passthrough(index, mods, key, ignore, fold)
  local d = fold and fold[key]
  local b = d and index[M.grabbed(mods, d, ignore)]
  return b or index[M.grabbed(mods, key, ignore)]
end

-- bindings -> { [combo] = binding }: the passthrough vimado/modes.lua runs
-- while a mode holds the keyboard
function M.index(bindings)
  local by = {}
  for _, b in ipairs(bindings) do by[b.combo] = b end
  return by
end

return M
