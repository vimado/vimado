-- vimado/menus.lua — pure specs for the desktop right-click menu (mockup
-- app.jsx context menu) and the command palette. Rendering + actions live in
-- vimado/deskmenu.lua and vimado/cmdpalette.lua.
-- Entries: { section = "..." } | { sep = true } |
--          { prefix, label, keys = {...}, action, arg?, danger? }
local unpack = require("vimado.luacompat").unpack
local modehint = require("vimado.modehint")
local bindings = require("vimado.bindings")
local lines = require("vimado.lines")
local skin = require("vimado.skin")
local T = skin.t
local function worded(label) return skin.row_label(skin.active, label) end

local M = {}

-- `lines_` (optional): the screen's live lines, { { name = title }, ... }
-- (vimado/lines.title), one entry each; `cfg` (optional) adds the Files entry;
-- the palette passes neither (rowsrc lists the lines, apps lists Files).
-- a day/night theme pair's toggle (#286): only with a pair, so the stock
-- menu stays as designed
local function daynight() return { prefix = "◐", icon = "daynight", label = T("menu_daynight"), keys = { "mod", "shift", "z", "t" }, action = "daynight" } end

-- the keycaps of a normal-mode action from the installed bindings
-- (vimado.bindings.installed), so a `keys` override shows: its own global by
-- `id`, else its prefix's and the keys after it (path); none when neither is bound
function M.action_keys(installed, id, path, modkey)
  local prefix
  for _, b in ipairs(installed or {}) do
    if b.id == id and not b.prefix then return M.caps(b.mods, b.key, modkey) end
    if b.prefix and b.mode == "normal" and #b.keys == 1 and b.keys[1] == path[1] then prefix = b end
  end
  if not prefix then return {} end
  local keys = M.caps(prefix.mods, prefix.key, modkey)
  for i = 2, #path do keys[#keys + 1] = path[i] end
  return keys
end

function M.desk(lines_, cfg, installed)
  local items = {
    { section = T("menu_wm") },
    { prefix = "▣", icon = "terminal", label = T("menu_launcher"),   keys = { "mod", "r" },        action = "launcher" },
    { prefix = ">", icon = "palette", label = T("menu_palette"), keys = { "mod", ":" },        action = "palette" },
    -- prefix filled in at open time with the live layout glyph
    { prefix = nil, icon = "layout", label = T("menu_layout"),    keys = { "mod", "spc" },      action = "layout" },
    { prefix = "◧", icon = "docked", label = T("menu_gutter"),
      keys = M.action_keys(installed, "toggle gutter", { "Z", "b" }, cfg and cfg.modkey), action = "gutter" },
    { prefix = "↻", icon = "restart", label = T("menu_restart"), keys = { "mod", "shift", "z", "R" }, action = "restart" },
  }
  if cfg and cfg.theme_pair then items[#items + 1] = daynight() end
  items[#items + 1] = { prefix = "✎", icon = "editor", label = T("menu_config"), keys = { "mod", "shift", "z", "c" }, action = "config" }
  items[#items + 1] = { sep = true }
  items[#items + 1] = { section = T("menu_lines") }
  for i, t in ipairs(lines_ or {}) do
    items[#items + 1] = { prefix = tostring(i), label = lines.label(i, t.name),
      keys = i <= 9 and { "mod", tostring(i) } or {}, action = "tag", arg = i }
  end
  items[#items + 1] = { sep = true }
  if cfg and cfg.file_manager then
    items[#items + 1] = { prefix = "▢", icon = "files", label = T("menu_files"), keys = {}, action = "spawn",
      arg = cfg.file_manager }
  end
  items[#items + 1] = { prefix = "⏻", icon = "power", label = T("menu_power"), keys = {},
    search = "power dialog", action = "power", danger = true }
  return items
end

-- launcher apps (mockup LAUNCHER_APPS): the palette's applications and the
-- launcher's list (M.app_rows) until a scan of the installed ones lands, and
-- whenever it found none (vimado/appscan.lua). keys only where a real binding
-- exists.
function M.apps(cfg)
  local term = cfg.terminal
  return {
    { glyph = "▣", icon = "terminal", name = "jupyter", cat = "science", cmd = "jupyter-lab" },
    { glyph = "◐", icon = "terminal", name = "kitty",   cat = "shell",   cmd = term, keys = { "mod", "enter" } },
    { glyph = "▢", icon = "files", name = "Files",   cat = "files",   cmd = cfg.file_manager },
    { glyph = "◇", icon = "browser", name = "firefox", cat = "web",     cmd = "firefox" },
    { glyph = "⌬", icon = "monitor", name = "btop",    cat = "system",  cmd = term .. " -e btop" },
    { glyph = "▢", icon = "editor", name = "neovim",  cat = "editor",  cmd = term .. " -e " .. cfg.editor },
    { glyph = "✦", icon = "music", name = "ncmpcpp", cat = "media",   cmd = term .. " -e ncmpcpp" },
  }
end

-- argv that opens `path` in the configured editor, in the terminal: terminal,
-- "-e", editor, path. The knobs are command lines split on whitespace (no
-- quoting); the path is one argv entry, never parsed by a shell.
function M.edit_argv(cfg, path)
  local argv = {}
  for w in (cfg.terminal .. " -e " .. cfg.editor):gmatch("%S+") do argv[#argv + 1] = w end
  argv[#argv + 1] = path
  return argv
end

-- the configured terminal, editor and file manager (docs/CUSTOMIZING.md):
-- pinned above the installed apps, which know nothing of these knobs. No
-- `app`: they aren't counted or ranked out of the first rows.
function M.pinned(cfg)
  return {
    { glyph = "▣", icon = "terminal", label = "Terminal", hint = cfg.terminal, keys = { "mod", "enter" }, action = "spawn",
      arg = cfg.terminal, pinned = true },
    { glyph = "▢", icon = "editor", label = "Editor", hint = cfg.editor, keys = {}, action = "spawn",
      arg = cfg.terminal .. " -e " .. cfg.editor, pinned = true },
    { glyph = "◐", icon = "files", label = T("menu_files"), hint = cfg.file_manager, keys = {}, action = "spawn",
      arg = cfg.file_manager, pinned = true },
  }
end

-- M.apps as palette rows (spawn rows without `app`: not counted)
function M.app_rows(cfg)
  local rows = {}
  for _, a in ipairs(M.apps(cfg)) do
    rows[#rows + 1] = { glyph = a.glyph, icon = a.icon, label = a.name, hint = a.cat, keys = a.keys or {},
      action = "spawn", arg = a.cmd }
  end
  return rows
end

-- X modifier / keysym names -> the keycap text the menus print
local MODS = { Control = "ctl", Shift = "shift", Mod1 = "alt" }
local KEYS = { Return = "enter", space = "spc", Escape = "esc", Tab = "tab", Print = "print",
  XF86AudioRaiseVolume = "vol+", XF86AudioLowerVolume = "vol-", XF86AudioMute = "mute",
  XF86AudioPlay = "play", XF86AudioNext = "next", XF86AudioPrev = "prev",
  XF86MonBrightnessUp = "bri+", XF86MonBrightnessDown = "bri-",
  semicolon = ";", colon = ":", comma = ",", period = ".", slash = "/", question = "?", apostrophe = "'",
  bracketleft = "[", bracketright = "]", minus = "-", equal = "=", grave = "`", backslash = "\\" }
local GROUP_GLYPH = { launcher = "▣", layout = "田", tag = "#", client = "▢", awesome = "↻",
  media = "✦" }
local GROUP_ICON = { launcher = "terminal", layout = "layout", tag = "line", client = "client", awesome = "restart",
  media = "music" }

local function keycap(key)
  local code = tonumber(key:match("^#(%d+)$") or "")
  -- keycodes 10..19 are the digit row 1..9, 0 (bound by code: layout-proof)
  if code and code >= 10 and code <= 19 then return tostring((code - 9) % 10) end
  return KEYS[key] or key:lower()
end
M.keycap = keycap

-- base keysym -> the character Shift types on it, on the user's layout
-- (vimado/digitrow.lua shifted, set by vimado/init.lua); nil: the US one
M.shifted = nil

-- a combo's modifiers and key as they are read: Mod4+Shift+semicolon is mod+:
function M.typed(mods, key) return bindings.typed(mods, key, M.shifted) end

-- the same as keycaps: { "mod", "shift", "r" }
function M.caps(mods, key, modkey)
  local out = {}
  mods, key = M.typed(mods, key)
  for _, m in ipairs(mods) do out[#out + 1] = m == modkey and "mod" or MODS[m] or m:lower() end
  out[#out + 1] = keycap(key)
  return out
end

-- a combo ("Mod4+semicolon") as the menus print it ("mod+;")
function M.combo(combo, modkey)
  local parts = {}
  for p in combo:gmatch("[^+]+") do parts[#parts + 1] = p end
  local key = table.remove(parts)
  return table.concat(M.caps(parts, key, modkey), "+")
end

-- awful.key.hotkeys records ({ mod, key, description, group }) -> palette
-- rows. The per-tag bindings collapse to one "view tag n · mod 1..9" row
-- each, whose `each` holds their own rows: Enter lists them to pick n (#507).
-- `hotkey` points back at the record so the runtime can run it.
function M.keys(hotkeys, modkey)
  local rows, seen = {}, {}
  for i, hk in ipairs(hotkeys or {}) do
    if hk.description and hk.key then
      local keys = M.caps(hk.mod or {}, hk.key, modkey)
      local cap = table.remove(keys)
      local label, n = worded(hk.description):gsub("%f[%d]%d+%f[%D]", "n")
      local row = { glyph = GROUP_GLYPH[hk.group] or "›", icon = GROUP_ICON[hk.group] or "mode", label = worded(hk.description),
        hint = hk.group, keys = keys, hotkey = i }
      local one
      if n > 0 and cap:match("^%d$") then
        one = { glyph = row.glyph, icon = row.icon, label = row.label, hint = row.hint, keys = { unpack(keys) }, hotkey = i }
        one.keys[#one.keys + 1] = cap
        row.label, row.hotkey, row.each = label, nil, {}
        keys[#keys + 1] = "1..9"
      else
        keys[#keys + 1] = cap
      end
      local id = row.label .. "|" .. table.concat(keys, "+")
      if not seen[id] then seen[id] = row; rows[#rows + 1] = row end
      if one and seen[id].each then table.insert(seen[id].each, one) end
    end
  end
  -- mockup keys.txt lines that aren't awful.key bindings: desk menu actions
  rows[#rows + 1] = { glyph = "×", icon = "close", label = worded("close launcher, menus, power dialog"), keys = { "esc" }, action = "close" }
  rows[#rows + 1] = { glyph = "☰", icon = "layout", label = worded("awesome menu"), hint = "root", keys = { "right-click" },
    action = "menu" }
  return rows
end

-- the command palette (mockup launcher.jsx Palette): applications, the desk
-- menu's commands (its gutter row is a key's row there already), every keybinding. Rows: { glyph, label, hint?, keys,
-- action?, arg?, hotkey?, each?, danger? }: every row does something on
-- Enter (#507). app_rows: the installed apps (vimado/apps.lua rows, #248),
-- after M.pinned; nil or empty (no scan yet) falls back to M.apps.
-- tutoring: inside a vimado tutor lesson (VIMADO_TUTOR), which drops :tutor.
function M.palette(cfg, hotkeys, modkey, app_rows, tutoring)
  local apps
  if app_rows and #app_rows > 0 then
    apps = M.pinned(cfg)
    for _, r in ipairs(app_rows) do apps[#apps + 1] = r end
  else
    apps = M.app_rows(cfg)
  end
  local wm = {}
  for _, it in ipairs(M.desk(nil, { theme_pair = cfg.theme_pair })) do
    if it.label and it.action ~= "palette" and it.action ~= "gutter" then
      local row = { glyph = it.prefix, icon = it.icon, label = it.label, keys = it.keys,
        action = it.action, arg = it.arg, danger = it.danger, search = it.search }
      wm[#wm + 1] = row
    end
  end
  -- the on-screen keyboard (#464): the palette's `osk`, Zk's action
  if cfg.osk and cfg.osk.enabled then
    table.insert(wm, #wm, { glyph = "⌨", icon = "keyboard", label = T("menu_osk"), keys = { "mod", "shift", "z", "k" },
      action = "osk" })
  end
  -- :tutor (#271): a lesson in a nested vimado, never inside a lesson's own
  if not tutoring and cfg.root then
    table.insert(wm, #wm, { glyph = "?", icon = "palette", label = T("menu_tutor"), keys = {}, action = "tutor",
      arg = { cfg.root .. "bin/vimado-tutor" } })
  end
  return {
    { title = T("menu_apps"), note = "mod+r", items = apps },
    { title = T("menu_wm"), note = T("menu_wm_note"), items = wm },
    { title = T("menu_keys"), note = "Zs", items = M.keys(hotkeys, modkey) },
  }
end

-- the palette's modes section (#162): one row per labelled key of each mode,
-- sub-states flattened ("t ." under normal). Enter runs the key in its mode
-- (vimado/modes.lua run_in, #507): `mode` names it, `mode_keys` are the keys; a
-- row that needs a key of yours (f{c}, m{a}) stops before it and waits. modes: the list of
-- vimado/modes.lua modes(); note: the key that enters normal mode, or nil
function M.modes(modes, note, modkey)
  local items = {}
  for _, m in ipairs(modes) do
    for _, leaf in ipairs(modehint.leaves(m.keytable)) do
      items[#items + 1] = { glyph = "›", icon = "mode", label = worded(leaf.label), hint = m.label, keys = leaf.keys,
        mode = m.name, mode_keys = leaf.path or leaf.prefix }
    end
  end
  return { title = "modes", note = note and M.combo(note, modkey), items = items }
end

-- info: vimado.modes.info() -> the mode palette's one section (#220): the
-- current table's labelled leaves as runnable rows. A row's mode_keys are fed
-- to the mode (vimado/modes.lua feed) as if typed; rows a pattern needs (f{c},
-- m{a}) are left out: the palette can't type the letter for you.
function M.mode_rows(info)
  local items = {}
  for _, leaf in ipairs(modehint.leaves(info.table)) do
    if leaf.path then
      items[#items + 1] = { glyph = "›", icon = "mode", label = worded(leaf.label), keys = leaf.keys, mode_keys = leaf.path }
    end
  end
  local title = info.mode_label or info.mode
  if info.keys and #info.keys > 0 then title = ("%s · %s %s"):format(title, info.pending, info.label or "") end
  return { title = title, items = items }
end

-- case-insensitive substring over label, hint, keycaps and a row's `search`
-- text (an app's category word, GenericName, Keywords); empty sections drop
function M.filter(sections, query)
  local q = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local out = {}
  for _, s in ipairs(sections) do
    local items = {}
    for _, it in ipairs(s.items) do
      local hay = (it.label .. " " .. (it.hint or "") .. " " .. table.concat(it.keys or {}, " ") .. " "
        .. (it.search or "")):lower()
      if q == "" or hay:find(q, 1, true) then items[#items + 1] = it end
    end
    if #items > 0 then out[#out + 1] = { title = s.title, note = s.note, items = items } end
  end
  return out
end

return M
