-- vimado/menus.lua — pure specs for the desktop right-click menu (mockup
-- app.jsx context menu) and the mod+p palette. Rendering + actions live in
-- vimado/deskmenu.lua and vimado/cmdpalette.lua.
-- Entries: { section = "..." } | { sep = true } |
--          { prefix, label, keys = {...}, action, arg?, danger? }
local modehint = require("vimado.modehint")

local M = {}

-- tags named "·" are placeholders (see glyphs.desk); the menu skips them
local function named(name) return name and name ~= "" and name ~= "·" end

-- `cfg` (optional) adds the Files entry; the palette omits it (apps lists it).
function M.desk(tags, cfg)
  local items = {
    { section = "awesome wm" },
    { prefix = "▣", label = "open launcher",   keys = { "mod", "r" },        action = "launcher" },
    { prefix = ">", label = "command palette", keys = { "mod", "p" },        action = "palette" },
    -- prefix filled in at open time with the live layout glyph
    { prefix = nil, label = "cycle layout",    keys = { "mod", "spc" },      action = "layout" },
    { prefix = "↻", label = "restart awesome", keys = { "mod", "shift", "r" }, action = "restart" },
    { sep = true },
    { section = "workspaces" },
  }
  for i, t in ipairs(tags or {}) do
    if named(t.name) then
      items[#items + 1] = { prefix = tostring(i), label = t.name,
        keys = { "mod", tostring(i) }, action = "tag", arg = i }
    end
  end
  items[#items + 1] = { sep = true }
  if cfg and cfg.file_manager then
    items[#items + 1] = { prefix = "▢", label = "Files", keys = {}, action = "spawn",
      arg = cfg.file_manager }
  end
  items[#items + 1] = { prefix = "⏻", label = "logout / shutdown", keys = {},
    action = "power", danger = true }
  return items
end

-- launcher apps (mockup LAUNCHER_APPS): the native menu fallback and the
-- mod+p palette both list these. keys only where a real binding exists.
function M.apps(cfg)
  local term = cfg.terminal
  return {
    { glyph = "▣", name = "jupyter", cat = "science", cmd = "jupyter-lab" },
    { glyph = "◐", name = "kitty",   cat = "shell",   cmd = term, keys = { "mod", "enter" } },
    { glyph = "▢", name = "Files",   cat = "files",   cmd = cfg.file_manager },
    { glyph = "◇", name = "firefox", cat = "web",     cmd = "firefox" },
    { glyph = "⌬", name = "btop",    cat = "system",  cmd = term .. " -e btop" },
    { glyph = "▢", name = "neovim",  cat = "editor",  cmd = term .. " -e " .. cfg.editor },
    { glyph = "✦", name = "ncmpcpp", cat = "media",   cmd = term .. " -e ncmpcpp" },
  }
end

-- X modifier / keysym names -> the keycap text the menus print
local MODS = { Control = "ctl", Shift = "shift", Mod1 = "alt" }
local KEYS = { Return = "enter", space = "spc", Escape = "esc", Tab = "tab", Print = "print",
  XF86AudioRaiseVolume = "vol+", XF86AudioLowerVolume = "vol-", XF86AudioMute = "mute",
  XF86AudioPlay = "play", XF86AudioNext = "next", XF86AudioPrev = "prev",
  XF86MonBrightnessUp = "bri+", XF86MonBrightnessDown = "bri-" }
local GROUP_GLYPH = { launcher = "▣", layout = "田", tag = "#", client = "▢", awesome = "↻",
  media = "✦" }

local function keycap(key)
  local code = tonumber(key:match("^#(%d+)$") or "")
  -- keycodes 10..19 are the digit row 1..9, 0 (bound by code: layout-proof)
  if code and code >= 10 and code <= 19 then return tostring((code - 9) % 10) end
  return KEYS[key] or key:lower()
end

-- awful.key.hotkeys records ({ mod, key, description, group }) -> palette
-- rows. The per-tag bindings collapse to one inert "view tag n · mod 1..9"
-- row each; `hotkey` points back at the record so the runtime can run it.
function M.keys(hotkeys, modkey)
  local rows, seen = {}, {}
  for i, hk in ipairs(hotkeys or {}) do
    if hk.description and hk.key then
      local keys = {}
      for _, m in ipairs(hk.mod or {}) do keys[#keys + 1] = m == modkey and "mod" or MODS[m] or m:lower() end
      local cap = keycap(hk.key)
      local label, n = hk.description:gsub("%f[%d]%d+%f[%D]", "n")
      local row = { glyph = GROUP_GLYPH[hk.group] or "›", label = hk.description,
        hint = hk.group, keys = keys, hotkey = i }
      if n > 0 and cap:match("^%d$") then
        row.label, row.hotkey = label, nil
        keys[#keys + 1] = "1..9"
      else
        keys[#keys + 1] = cap
      end
      local id = row.label .. "|" .. table.concat(keys, "+")
      if not seen[id] then seen[id] = true; rows[#rows + 1] = row end
    end
  end
  -- mockup keys.txt lines that aren't awful.key bindings: reference only
  rows[#rows + 1] = { glyph = "×", label = "close launcher, menus, power dialog", keys = { "esc" } }
  rows[#rows + 1] = { glyph = "☰", label = "awesome menu", hint = "root", keys = { "right-click" } }
  return rows
end

-- the mod+p palette (mockup launcher.jsx Palette): applications, the desk
-- menu's commands, every keybinding. Rows: { glyph, label, hint?, keys,
-- action?, arg?, hotkey?, danger? }; a row with neither action nor hotkey
-- is reference only.
function M.palette(cfg, hotkeys, modkey)
  local apps = {}
  for _, a in ipairs(M.apps(cfg)) do
    apps[#apps + 1] = { glyph = a.glyph, label = a.name, hint = a.cat, keys = a.keys or {},
      action = "spawn", arg = a.cmd }
  end
  local wm = {}
  for _, it in ipairs(M.desk(cfg.tags)) do
    if it.label and it.action ~= "palette" then
      local row = { glyph = it.prefix, label = it.label, keys = it.keys,
        action = it.action, arg = it.arg, danger = it.danger }
      if it.action == "tag" then
        row.label, row.hint = "workspace " .. it.label, "tag " .. it.arg
      end
      wm[#wm + 1] = row
    end
  end
  return {
    { title = "applications", note = "mod+r", items = apps },
    { title = "awesome wm", note = "right-click root", items = wm },
    { title = "keybindings", note = "mod+s", items = M.keys(hotkeys, modkey) },
  }
end

-- the palette's modes section (#162): one inert reference row per labelled key
-- of each mode, sub-states flattened ("t ." under normal). modes: the list of
-- vimado/modes.lua modes(); note: the key that enters normal mode, or nil
function M.modes(modes, note)
  local items = {}
  for _, m in ipairs(modes) do
    for _, leaf in ipairs(modehint.leaves(m.keytable)) do
      items[#items + 1] = { glyph = "›", label = leaf.label, hint = m.label, keys = leaf.keys }
    end
  end
  return { title = "modes", note = note, items = items }
end

-- case-insensitive substring over label, hint and keycaps; empty sections drop
function M.filter(sections, query)
  local q = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local out = {}
  for _, s in ipairs(sections) do
    local items = {}
    for _, it in ipairs(s.items) do
      local hay = (it.label .. " " .. (it.hint or "") .. " " .. table.concat(it.keys or {}, " ")):lower()
      if q == "" or hay:find(q, 1, true) then items[#items + 1] = it end
    end
    if #items > 0 then out[#out + 1] = { title = s.title, note = s.note, items = items } end
  end
  return out
end

return M
