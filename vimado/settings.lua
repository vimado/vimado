-- vimado/settings.lua — resolve the live config: defaults < user file < setup opts.
-- Pure: no AwesomeWM requires.
local luacompat = require("vimado.luacompat")
local guard = require("vimado.guard")
local defaults = require("vimado.defaults")
local clientprops = require("vimado.clientprops")
local palette = require("vimado.palette")
local wallrotate = require("vimado.wallrotate")
local density = require("vimado.density")
local mcp_policy = require("vimado.mcp.policy")
local modal = require("vimado.modal")
local launchroles = require("vimado.launchroles")
local scratch = require("vimado.scratch")
local palettegrid = require("vimado.palettegrid")
local daynight = require("vimado.daynight")
local minimap = require("vimado.minimap")
local aux = require("vimado.aux")
local clientactions = require("vimado.clientactions")
local longpress = require("vimado.longpress")
local fold = require("vimado.fold")
local zen = require("vimado.zen")
local dock = require("vimado.dock")
local inset = require("vimado.inset")
local help = require("vimado.help")
local lines = require("vimado.lines")
local client_rules = require("vimado.client_rules")
local autostart = require("vimado.autostart")
local osk = require("vimado.osk")
local scroller = require("vimado.scroller")
local oskcmd = require("vimado.oskcmd")

local S = {}

-- The key sets below (and the KEYS / FIELDS of the modules checked here) are
-- fields, not locals: the config reference is held to them (vimado/knobs.lua).
-- keys a user may set that have no default value
-- keys: action id (an awful.key description) -> global combo | false (ADR 0014)
-- launch: letter | role -> desktop ID | command | false (vimado/launchroles.lua, #266)
-- scratch: name -> scratchpad entry (vimado/scratch.lua, #287)
-- mode_keys: mode -> keytable fragment of user actions (S.check_mode_keys, #288)
-- modes: name -> a whole user mode (S.check_modes, #656)
S.OPTIONAL = { launcher_cmd = "string", screenshot_cmd = "string", keys = "table", launch = "table",
  scratch = "table", mode_keys = "table", modes = "table" }
-- keys that take more than one type; vimado.ai validates its own table,
-- mcp's is checked here (vimado.mcp.policy is pure)
S.EITHER = { ai = { boolean = true, table = true }, mcp = { boolean = true, table = true },
  modal = { boolean = true, table = true }, keyhint = { boolean = true, table = true },
  theme = { string = true, table = true }, client_actions = { boolean = true, table = true },
  long_press = { string = true, boolean = true }, gutter = { boolean = true, string = true }, insets = { boolean = true, table = true } }
-- keys dynamic lines retired (ADR 0015): a config that still sets them loads,
-- they are ignored, and resolve() warns; line_rules (#228) replace them
S.DEPRECATED = { tags = "table", app_tags = "table", tag_inks = "boolean" }
S.DEPRECATED_WHY = {
  tags = "lines are dynamic; line_rules name them",
  app_tags = "lines are dynamic; line_rules route apps to named lines",
  tag_inks = "every line takes global_ink",
}
-- renamed knobs (#324): the old key still loads as the new one, with a warning
S.ALIASES = { aux_bar = "gutter" }
-- renamed theme ids (#520): the old id still loads as the new one, with a
-- warning. Dropped in a later release.
S.THEME_ALIASES = { ["nahui-forest"] = "nahui-vivid", ["nahui-forest-light"] = "nahui-vivid-light" }
-- pre-design-system theme ids: fail with the new name (no silent alias)
local RENAMED_THEMES = { paper = "manga-kami", night = "manga-yoru" }

local function is_list(t) return type(t) == "table" and t[1] ~= nil end

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

-- value maps where `false` removes a key (`wallpaper_images = { full = false }`
-- drops one); everywhere else `false` is a plain value (a boolean knob).
local DROPPABLE = { wallpaper_sfx_jp = true, wallpaper_images = true }

-- new table: base with over applied. Maps merge recursively, lists are
-- replaced whole. `drop`: false removes the key (set for DROPPABLE maps only).
local function merge(base, over, drop)
  local out = copy(base)
  for k, v in pairs(over) do
    if drop and v == false then
      out[k] = nil
    elseif type(v) == "table" and type(out[k]) == "table"
        and not is_list(v) and not is_list(out[k]) then
      out[k] = merge(out[k], v, drop == nil and DROPPABLE[k] or false)
    else
      out[k] = copy(v)
    end
  end
  return out
end
function S.merge(base, over) return merge(base, over or {}) end

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  return keys
end

local function one_of(set) return table.concat(sorted_keys(set), ", ") end

-- power.critical_action values (vimado/idle.lua maps them to commands)
S.CRITICAL_ACTIONS = { suspend = true, hibernate = true, poweroff = true }

S.WALL_MODES = { pattern = true, panel = true, full = true }

-- a line's layout: awesome's names (vimado.layouts maps them to suits)
S.LAYOUTS = { tile = true, tileleft = true, tilebottom = true, fair = true,
              fairh = true, bsp = true, scroll = true, spiral = true, dwindle = true, max = true }
-- the mockup's names, rejected with the awesome one rather than aliased
S.RENAMED = { master = "tile", ["cols-2"] = "fair", mono = "max" }

-- a trial window's terminal: xterm, which the trial needs anyway, where the
-- configured one isn't installed. found(program): is it on PATH?
function S.trial_terminal(terminal, found)
  if not found(terminal:match("^%S+") or "") and found("xterm") then return "xterm" end
  return terminal
end

-- a new line scrolls (ADR 0027), on a portrait screen too (the user's call,
-- #593) (t: a table that may carry its own layout)
function S.tag_layout(t)
  return t.layout or "scroll"
end

-- minimap knobs (#275): over is the user's part (unknown keys), cfg the
-- merged one -> nil or an error naming the rule
S.LABEL_KEYS = { class = true, name = true, label = true, program = true }
function S.minimap(over, cfg)
  for _, k in ipairs(sorted_keys(over or {})) do
    if defaults.minimap[k] == nil then
      return ("unknown key 'minimap.%s' (one of: %s)"):format(k, one_of(defaults.minimap))
    end
  end
  if luacompat.math_type(cfg.rows) ~= "integer" or cfg.rows < 1 then
    return "'minimap.rows' must be a whole number of rows, 1 or more"
  end
  if luacompat.math_type(cfg.cols) ~= "integer" or cfg.cols < 1 or cfg.cols > 8 then
    return "'minimap.cols' must be a whole number of cells a row, 1 to 8"
  end
  if type(cfg.marks) ~= "boolean" and type(cfg.marks) ~= "function" then
    return "'minimap.marks' must be true, false or a function(ctx) -> letter"
  end
  if cfg.line_names ~= "off" and cfg.line_names ~= "named" then
    return "'minimap.line_names' must be \"off\" or \"named\""
  end
  local labels = cfg.labels
  if type(labels) ~= "table" then return "'minimap.labels' must be a list of rules" end
  local n = 0
  for _ in pairs(labels) do n = n + 1 end
  if n ~= #labels then return "'minimap.labels' must be a list of rules, like { { class = \"firefox\", label = \"ff\" } }" end
  for i, r in ipairs(labels) do
    local at = ("'minimap.labels[%d]'"):format(i)
    if type(r) == "function" then -- fn(ctx) -> label (#652), resolved per cell
    elseif type(r) ~= "table" then
      return at .. " must be a table { class, name?, label }, { program, label } or a function(ctx) -> label"
    else
      for _, k in ipairs(sorted_keys(r)) do
        if not S.LABEL_KEYS[k] then return ("%s: unknown key '%s' (one of: %s)"):format(at, tostring(k), one_of(S.LABEL_KEYS)) end
      end
      if r.program ~= nil then -- a terminal's program (#710, vimado/termname.lua)
        if type(r.program) ~= "string" or r.program == "" then return at .. ": program must be a non-empty string" end
        if r.class ~= nil or r.name ~= nil then return at .. ": a program rule takes no class or name" end
      elseif type(r.class) ~= "string" or r.class == "" then return at .. ": class must be a non-empty string" end
      if r.name ~= nil and (type(r.name) ~= "string" or not pcall(string.find, "", r.name)) then
        return at .. ": name is not a valid Lua pattern"
      end
      if type(r.label) ~= "string" or r.label == "" then return at .. ": label must be a non-empty string" end
      local cols = minimap.columns(r.label)
      if not cols then return ("%s: label %q is not valid UTF-8"):format(at, r.label) end
      if cols > 2 then return ("%s: label \"%s\" is %d columns wide (at most 2)"):format(at, r.label, cols) end
    end
  end
end

-- nil if `over` (a partial config) is valid and `cfg` (it merged over the
-- lower layers) is consistent; else the first error, naming the key.
-- user actions (#288): { label, run } on a `keys` combo or a `mode_keys` key.
-- run: a function(ctx), a shell command, or an argv list (vimado/userkeys.lua)
S.ACTION_KEYS = { label = true, run = true }
S.MODE_ACTION_KEYS = { label = true, run = true, global = true }
-- the modes mode_keys may add to (vimado/modes.lua registers them; the
-- palette's cmdline mode runs on its own grabber)
S.USER_MODES = { normal = true, visual = true, media = true, client = true, pointer = true }
-- keytable fields a parts table may set that mode_keys doesn't take (YAGNI)
local KEYTABLE_FIELDS = { timeout = true, single_shot = true, patterns = true, after = true,
                          after_timeout = true }

local function check_global(g, where, modkey)
  if g == nil or g == false then return nil end
  if type(g) ~= "string" then return ("%s.global must be a combo or false"):format(where) end
  local ok, why = S.key_combo(g, modkey)
  if not ok then return ("%s.global %s"):format(where, why) end
end

-- v: { label, run [, global] } -> nil or why. fields: the keys v may hold
function S.check_action(v, where, fields, modkey)
  for _, k in ipairs(sorted_keys(v)) do
    if not fields[k] then
      return ("%s: unknown field '%s' (one of: %s)"):format(where, k, one_of(fields))
    end
  end
  if type(v.label) ~= "string" or v.label == "" then
    return ("%s needs a label (the keyhint and Zs text)"):format(where)
  end
  local run = v.run
  local ok = type(run) == "function" or (type(run) == "string" and run ~= "")
  if type(run) == "table" and #run > 0 then
    ok = true
    for i, a in pairs(run) do
      if type(i) ~= "number" or type(a) ~= "string" then ok = false end
    end
  end
  if not ok then
    return ("%s.run must be a function, a shell command or an argv list of strings"):format(where)
  end
  return check_global(v.global, where, modkey)
end

-- a mode_keys node: an action { label, run } or a sub-state { [label], <key> = node... }
-- own: nil for mode_keys, else { name, fields } for a user mode's keys (#656)
local function check_node(t, mode, path, modkey, own)
  local where = own and ("'modes.%s.keys' key '%s'"):format(own.name, table.concat(path, " "))
    or ("'mode_keys.%s' key '%s'"):format(mode, table.concat(path, " "))
  local fields = own and own.fields or S.MODE_ACTION_KEYS
  if type(t) ~= "table" then
    return ("%s must be an action { label = ..., run = ... } or a sub-state of keys"):format(where)
  end
  if t.run ~= nil then return S.check_action(t, where, fields, modkey) end
  if t.label ~= nil and (type(t.label) ~= "string" or t.label == "") then
    return ("%s: label must be a non-empty string"):format(where)
  end
  local err = check_global(t.global, where, modkey)
  if err then return err end
  if own and t.global ~= nil then return ("%s: a user mode's keys take no global"):format(where) end
  local keys = {}
  for k in pairs(t) do
    if type(k) ~= "string" or k == "" then
      return ("%s: key names must be strings, got %s %s"):format(where, type(k), tostring(k))
    end
    if KEYTABLE_FIELDS[k] then return ("%s: '%s' isn't supported in mode_keys"):format(where, k) end
    if k ~= "label" and k ~= "global" then keys[#keys + 1] = k end
  end
  if #keys == 0 then return ("%s: a sub-state needs at least one key"):format(where) end
  table.sort(keys)
  for _, k in ipairs(keys) do
    local p = { luacompat.unpack(path) }
    p[#p + 1] = k
    err = check_node(t[k], mode, p, modkey, own)
    if err then return err end
  end
end

-- mode_keys = { normal = { ["\\"] = { label = "leader", w = { label = "vm", run = ... } } } }
-- -> nil or why. Shape only: clashes with vimado's keys need the keytables
-- (vimado/bindings.lua user_merge, at startup).
function S.check_mode_keys(mk, modkey)
  for _, mode in ipairs(sorted_keys(mk)) do
    if not S.USER_MODES[mode] then
      return ("unknown mode 'mode_keys.%s' (one of: %s)"):format(mode, one_of(S.USER_MODES))
    end
    local t = mk[mode]
    if type(t) ~= "table" then return ("'mode_keys.%s' must be a table of keys"):format(mode) end
    for k in pairs(t) do
      if type(k) ~= "string" or k == "" or k == "label" or k == "global" or KEYTABLE_FIELDS[k] then
        return ("'mode_keys.%s': %s isn't a key name"):format(mode, tostring(k))
      end
    end
    for _, k in ipairs(sorted_keys(t)) do
      local err = check_node(t[k], mode, { k }, modkey)
      if err then return err end
    end
  end
end

-- ── user modes (#656) ───────────────────────────────────────────────────
-- modes = { music = { label = "music", enter = "mod+y" | { "Z", "m" }, timeout = 3,
--   keys = { p = { label = "play", run = ..., [exit = true] } } } }
-- A user mode's keys are mode_keys' nodes without `global`, plus `exit`.
S.MODE_FIELDS = { label = true, enter = true, timeout = true, keys = true }
S.USER_MODE_ACTION = { label = true, run = true, exit = true }
-- names a user mode can't take: vimado's registered modes, the query's mode, the
-- transient close? question
local RESERVED_MODES = { normal = true, visual = true, media = true, client = true, pointer = true,
                         cmdline = true, close = true, insert = true }

-- -> nil or why. Shape only: a clashing key is skipped and toasted at startup
-- (vimado/bindings.lua user_merge, vimado/init.lua).
function S.check_modes(modes, modkey)
  for _, name in ipairs(sorted_keys(modes)) do
    local where = ("'modes.%s'"):format(tostring(name))
    if type(name) ~= "string" or not name:match("^[%a_][%w_%-]*$") then
      return ("'modes.%s' isn't a mode name (letters, digits, _ and -)"):format(tostring(name))
    end
    if RESERVED_MODES[name] then
      return ("%s is vimado's own mode; add keys to it with mode_keys"):format(where)
    end
    local m = modes[name]
    if type(m) ~= "table" then return ("%s must be a table"):format(where) end
    for _, k in ipairs(sorted_keys(m)) do
      if not S.MODE_FIELDS[k] then
        return ("%s: unknown field '%s' (one of: %s)"):format(where, tostring(k), one_of(S.MODE_FIELDS))
      end
    end
    if m.label ~= nil and (type(m.label) ~= "string" or m.label == "") then
      return ("%s.label must be a non-empty string"):format(where)
    end
    if m.timeout ~= nil and (type(m.timeout) ~= "number" or m.timeout <= 0) then
      return ("%s.timeout must be a positive number of seconds"):format(where)
    end
    local e = m.enter
    if type(e) == "string" then
      local ok, why = S.key_combo(e, modkey)
      if not ok then return ("%s.enter %s"):format(where, why) end
    elseif type(e) == "table" and #e > 0 then
      for i, k in pairs(e) do
        if type(i) ~= "number" or type(k) ~= "string" or k == "" then
          return ("%s.enter must be a combo or a list of key names, like { \"Z\", \"m\" }"):format(where)
        end
      end
    else
      return ("%s needs enter: a combo (\"mod+y\") or a key path under normal mode ({ \"Z\", \"m\" })"):format(where)
    end
    if type(m.keys) ~= "table" or next(m.keys) == nil then
      return ("%s needs keys: at least one key of yours"):format(where)
    end
    local own = { name = name, fields = S.USER_MODE_ACTION }
    for k in pairs(m.keys) do
      if type(k) ~= "string" or k == "" or k == "label" or k == "global" or KEYTABLE_FIELDS[k] then
        return ("'modes.%s.keys': %s isn't a key name"):format(name, tostring(k))
      end
    end
    for _, k in ipairs(sorted_keys(m.keys)) do
      local err = check_node(m.keys[k], name, { k }, modkey, own)
      if err then return err end
    end
  end
end

-- the keys of a `modal` table
S.MODAL_KEYS = { key = true, reveal = true, bar_edge = true }
S.MODAL_DEFAULTS = { reveal = true, bar_edge = true }
-- the modes of wallpaper_images: those that show one
S.IMAGE_MODES = { panel = true, full = true }

function S.validate(over, cfg)
  for _, k in ipairs(sorted_keys(over)) do
    local v = over[k]
    if S.DEPRECATED[k] then
      if type(v) ~= S.DEPRECATED[k] then return ("'%s' must be a %s"):format(k, S.DEPRECATED[k]) end
    elseif S.EITHER[k] then
      if not S.EITHER[k][type(v)] then
        return ("'%s' must be a %s"):format(k, table.concat(sorted_keys(S.EITHER[k]), " or a "))
      end
    else
      local want = defaults[k] ~= nil and type(defaults[k]) or S.OPTIONAL[k]
      if not want then return ("unknown key '%s'"):format(k) end
      if type(v) ~= want then return ("'%s' must be a %s"):format(k, want) end
    end
  end

  if cfg.file_manager:match("^%s*$") then return "'file_manager' must not be empty" end

  local function renamed(key, id)
    if RENAMED_THEMES[id] then return ("'%s' %q was renamed to %q"):format(key, id, RENAMED_THEMES[id]) end
  end
  -- a day/night pair (#286); a string theme is checked as before
  local pair = type(cfg.theme) == "table" and cfg.theme or nil
  if pair then
    local err = daynight.check(pair, palette.themes, renamed)
    if err then return err end
  elseif renamed("theme", cfg.theme) then
    return renamed("theme", cfg.theme)
  end
  if not density.valid(cfg.density) then
    return ("'density' must be one of: %s"):format(table.concat(density.NAMES, ", "))
  end
  do
    local err = longpress.check(cfg.long_press)
    if err then return err end
  end
  if not pair and not palette.themes[cfg.theme] then
    return ("'theme' must be one of: %s"):format(one_of(palette.themes))
  end
  local inks = one_of(palette.ansi)
  if not palette.ansi[cfg.global_ink] then
    return ("'global_ink' must be one of: %s"):format(inks)
  end

  if type(cfg.max_lines) ~= "number" or cfg.max_lines % 1 ~= 0 or cfg.max_lines < 1 or cfg.max_lines > 100 then
    return "'max_lines' must be a whole number 1..100"
  end
  do
    local err = lines.check_rules(cfg.line_rules) or client_rules.check(cfg.client_rules)
      or require("vimado.rawrules").check(cfg.rules)
      or autostart.check(cfg.autostart) or oskcmd.check(cfg.osk)
      or require("vimado.api").check_init(cfg.init)
      or require("vimado.notifyrules").check(cfg.notifications, palette.ansi)
    if err then return err end
  end

  if not S.WALL_MODES[cfg.wallpaper_mode] then
    return ("'wallpaper_mode' must be one of: %s"):format(one_of(S.WALL_MODES))
  end
  for _, mode in ipairs(sorted_keys(cfg.wallpaper_images)) do
    if not S.IMAGE_MODES[mode] then
      return ("'wallpaper_images.%s': only panel and full take an image"):format(mode)
    end
    local err = wallrotate.validate(mode, cfg.wallpaper_images[mode])
    if err then return err end
  end

  -- power is a map, so `false` could drop a command the dialog spawns
  for _, k in ipairs(sorted_keys(over.power or {})) do
    if not defaults.power[k] then
      return ("unknown key 'power.%s' (one of: %s)"):format(k, one_of(defaults.power))
    end
  end
  for _, k in ipairs(sorted_keys(defaults.power)) do
    local v = cfg.power[k]
    if k == "idle" or k == "blank" or k == "suspend_after" then
      if type(v) ~= "number" or v % 1 ~= 0 or v < 0 then
        return ("'power.%s' must be whole seconds >= 0 (0 = %s)"):format(k, k == "blank" and "DPMS off" or "never")
      end
    elseif k == "critical_action" then
      if v ~= false and not S.CRITICAL_ACTIONS[v] then
        return ("'power.critical_action' must be false or one of: %s"):format(one_of(S.CRITICAL_ACTIONS))
      end
    elseif type(v) ~= "string" then
      return ("'power.%s' must be a string"):format(k)
    end
  end
  if cfg.power.suspend_after > 0 and cfg.power.idle == 0 then
    -- no screensaver, so xss-lock never sets the idle hint suspend_after reads
    return "'power.suspend_after' needs 'power.idle' > 0 (the idle lock it counts from)"
  end
  for _, k in ipairs(sorted_keys(over.battery or {})) do
    if not defaults.battery[k] then
      return ("unknown key 'battery.%s' (one of: %s)"):format(k, one_of(defaults.battery))
    end
  end
  for _, k in ipairs(sorted_keys(defaults.battery)) do
    local v = cfg.battery[k]
    if type(v) ~= "number" or v % 1 ~= 0 or v < 0 or v > 100 then
      return ("'battery.%s' must be a whole percent 0..100"):format(k)
    end
  end
  if cfg.battery.critical > cfg.battery.low then
    return "'battery.critical' must not be above 'battery.low'"
  end
  for _, k in ipairs(sorted_keys(over.wibar or {})) do
    if not defaults.wibar[k] then
      return ("unknown key 'wibar.%s' (one of: %s)"):format(k, one_of(defaults.wibar))
    end
  end
  local tmin = cfg.wibar.tasklist_min
  if type(tmin) ~= "number" or tmin % 1 ~= 0 or tmin < 0 then
    return "'wibar.tasklist_min' must be a whole number of clients >= 0 (0 = always show)"
  end
  for _, k in ipairs(sorted_keys(over.tasklist or {})) do
    if defaults.tasklist[k] == nil then
      return ("unknown key 'tasklist.%s' (one of: %s)"):format(k, one_of(defaults.tasklist))
    end
  end
  local mc = cfg.tasklist.max_chars
  if type(mc) ~= "number" or mc % 1 ~= 0 or mc < 2 then
    return "'tasklist.max_chars' must be a whole number of characters >= 2"
  end
  for _, k in ipairs(sorted_keys(over.titlebar or {})) do
    if defaults.titlebar[k] == nil then
      return ("unknown key 'titlebar.%s' (one of: %s)"):format(k, one_of(defaults.titlebar))
    end
  end
  if type(cfg.titlebar.foot) ~= "boolean" then return "'titlebar.foot' must be a boolean" end
  local PROPS = {}
  for _, id in ipairs(clientprops.ORDER) do PROPS[id] = true end
  local props, seen = cfg.titlebar.props, {}
  if type(props) ~= "table" then return "'titlebar.props' must be a list of property ids" end
  for i, id in pairs(props) do
    if type(i) ~= "number" or not PROPS[id] then
      return ("'titlebar.props' must list property ids (one of: %s), got %s")
        :format(table.concat(clientprops.ORDER, ", "), tostring(id))
    end
    if seen[id] then return ("'titlebar.props' lists %q twice"):format(id) end
    seen[id] = true
  end
  if type(cfg.wibar.focus_edge) ~= "boolean" then return "'wibar.focus_edge' must be true or false" end
  local cf = cfg.wibar.clock_format
  if type(cf) ~= "string" or cf == "" then
    return "'wibar.clock_format' must be a non-empty strftime string"
  end
  local cells
  do
    -- user cells (#655) first: the bar and the gutter place them by name
    local barslots, usercells = require("vimado.barslots"), require("vimado.usercells")
    local reserved = {}
    for _, id in ipairs(barslots.IDS) do reserved[id] = true end
    for id in pairs(aux.SECTIONS) do reserved[id] = true end
    local err = usercells.check(cfg.cells, reserved)
    if err then return err end
    cells = usercells.names(cfg.cells)
    err = barslots.check(cfg.wibar, cells)
    if err then return err end
  end
  local bad = S.minimap(over.minimap, cfg.minimap)
  if bad then return bad end
  bad = require("vimado.gutter").check(cfg.gutter)
  if bad then return bad end
  bad = aux.check_side(cfg.gutter_side)
  if bad then return bad end
  bad = aux.check_sections(cfg.gutter_sections, cells)
  if bad then return bad end
  bad = clientactions.check(cfg.client_actions)
  if bad then return bad end
  bad = fold.check(over.fold, cfg.fold)
  if bad then return bad end
  bad = zen.check(over.zen, cfg.zen)
  if bad then return bad end
  bad = dock.check(over.dock, cfg.dock)
  if bad then return bad end
  bad = inset.check(cfg.insets)
  if bad then return bad end
  bad = osk.check(over.osk, cfg.osk)
  if bad then return bad end
  bad = scroller.check(over.scroll, cfg.scroll)
  if bad then return bad end
  bad = help.check(over.docs, cfg.docs)
  if bad then return bad end
  for _, k in ipairs(sorted_keys(over.palette or {})) do
    if defaults.palette[k] == nil then
      return ("unknown key 'palette.%s' (one of: %s)"):format(k, one_of(defaults.palette))
    end
  end
  for _, k in ipairs({ "lua", "shell", "launcher_run" }) do
    if type(cfg.palette[k]) ~= "boolean" then return ("'palette.%s' must be a boolean"):format(k) end
  end
  bad = palettegrid.check(cfg.palette.view)
  if bad then return bad end
  if type(cfg.mcp) == "table" then
    local err = mcp_policy.validate(cfg.mcp)
    if err then return err end
  end
  if type(cfg.modal) == "table" then
    for _, k in ipairs(sorted_keys(cfg.modal)) do
      if not S.MODAL_KEYS[k] then
        return ("unknown key 'modal.%s' (one of: bar_edge, key, reveal)"):format(k)
      end
    end
    for _, k in ipairs({ "reveal", "bar_edge" }) do
      if cfg.modal[k] ~= nil and type(cfg.modal[k]) ~= "boolean" then
        return ("'modal.%s' must be a boolean"):format(k)
      end
    end
    if cfg.modal.key ~= nil then
      local ok, why = S.key_combo(cfg.modal.key)
      if not ok then return "'modal.key' " .. why end
    end
  end
  if type(cfg.keyhint) == "table" then
    local err = S.check_keyhint(cfg.keyhint)
    if err then return err end
  end
  -- ids aren't checked here: they live in the keytables (vimado/bindings warns);
  -- a non-string one (a list entry, [1] = ...) can't be a description
  for id in pairs(cfg.keys or {}) do
    if type(id) ~= "string" then
      return ("'keys' ids must be strings (an awful.key description), got %s %s"):format(type(id), tostring(id))
    end
  end
  for _, id in ipairs(sorted_keys(cfg.keys or {})) do
    local v = cfg.keys[id]
    -- a combo -> a user action (["mod+F12"] = { label = "term", run = ... }, #288)
    if type(v) == "table" and v.run ~= nil then
      local ok, why = S.key_combo(id, cfg.modkey)
      if not ok then return ("'keys[%q]': an action needs a combo as its key: %s"):format(id, why) end
      local err = S.check_action(v, ("'keys[%q]'"):format(id), S.ACTION_KEYS)
      if err then return err end
    -- a combo -> a key path of normal mode (["mod+F1"] = { "Z", "s" }, ADR 0016)
    elseif type(v) == "table" then
      local ok, why = S.key_combo(id, cfg.modkey)
      if not ok then return ("'keys[%q]': a key path needs a combo as its key: %s"):format(id, why) end
      if #v == 0 then return ("'keys[%q]' must be a key path like { \"Z\", \"s\" }"):format(id) end
      for i, k in pairs(v) do
        if type(i) ~= "number" or type(k) ~= "string" or k == "" then
          return ("'keys[%q]' must be a list of key names, like { \"Z\", \"s\" }"):format(id)
        end
      end
    elseif v ~= false then
      local ok, why = S.key_combo(v, cfg.modkey)
      if not ok then return ("'keys[%q]' %s, or false"):format(id, why) end
    end
  end
  for word, kana in pairs(cfg.wallpaper_sfx_jp) do
    if type(kana) ~= "string" then
      return ("'wallpaper_sfx_jp[%q]' must be a string"):format(tostring(word))
    end
  end
  if cfg.mode_keys then
    local err = S.check_mode_keys(cfg.mode_keys, cfg.modkey)
    if err then return err end
  end
  if cfg.modes then
    local err = S.check_modes(cfg.modes, cfg.modkey)
    if err then return err end
  end
  if cfg.launch then
    local err = launchroles.check(cfg.launch)
    if err then return err end
  end
  if cfg.scratch then return scratch.check(cfg.scratch) end
  return nil
end

local function config_home(getenv)
  local xdg = getenv("XDG_CONFIG_HOME")
  if not xdg or xdg == "" then xdg = (getenv("HOME") or "~") .. "/.config" end
  return xdg
end

-- the user file's path: $VIMADO_CONFIG, else XDG config dir.
function S.user_path(getenv)
  local explicit = getenv("VIMADO_CONFIG")
  if explicit and explicit ~= "" then return explicit end
  return config_home(getenv) .. "/vimado/config.lua"
end

-- the search templates for the modules beside a user file (#648):
-- require("mine.bar") loads <dir>/mine/bar.lua or <dir>/mine/bar/init.lua
function S.module_path(dir)
  return dir .. "/?.lua;" .. dir .. "/?/init.lua"
end

-- true for a name in vimado's namespace (ADR 0029): never a config-dir module
function S.reserved(name)
  return name:match("^([^./]+)") == "vimado"
end

-- name -> file of the config-dir modules found while load_user runs, else nil
local noting

-- require's searcher for the config dir's templates `mpath`. Not package.path:
-- a config kept beside a vimado/ directory (the checkout, a dir holding vimado's
-- runtime dir) would shadow vimado's own modules there, so vimado.* is skipped.
function S.config_searcher(mpath)
  return function(name)
    if S.reserved(name) then return "\n\tno config-dir module: vimado.* is vimado's namespace" end
    local file, err = package.searchpath(name, mpath)
    if not file then return err end
    if noting then noting[name] = file end
    local chunk, lerr = loadfile(file)
    if not chunk then
      error(("error loading module '%s' from file '%s':\n\t%s"):format(name, file, lerr), 2)
    end
    return chunk, file
  end
end

-- mpath -> its searcher, installed once per Lua state (right after preload,
-- so the config's modules come before the system's, as a prepended path would)
local installed = {}

local function install(mpath)
  if installed[mpath] then return end
  installed[mpath] = S.config_searcher(mpath)
  table.insert(luacompat.searchers, 2, installed[mpath])
end

-- forget installed searchers (specs: each test has its own dir)
function S.uninstall_searchers()
  for _, fn in pairs(installed) do
    for i, s in ipairs(luacompat.searchers) do
      if s == fn then table.remove(luacompat.searchers, i); break end
    end
  end
  installed = {}
end

-- the table a user file returns; nil, nil if it doesn't exist; nil, err if
-- it doesn't load, raises or returns something else. Its dir's modules become
-- requirable (config_searcher). Third value: the files of the config dir's
-- modules it required (reload_on_save watches them), sorted. `fresh`
-- (check_user): read those modules from disk, not package.loaded, and leave
-- package.loaded as it was, so a check has no side effects on the live session.
function S.load_user(path, fresh)
  local f = io.open(path, "r")
  if not f then return nil, nil, {} end
  f:close()
  local mpath = S.module_path(path:match("^(.*)/[^/]*$") or ".")
  install(mpath)
  local chunk, err = loadfile(path)
  if not chunk then return nil, err, {} end
  local hidden = {}
  if fresh then
    for name, mod in pairs(package.loaded) do
      if type(name) == "string" and not S.reserved(name) and package.searchpath(name, mpath) then
        hidden[name] = mod
      end
    end
    for name in pairs(hidden) do package.loaded[name] = nil end
  end
  local found = {}
  noting = found
  local ok, t = guard.protect(chunk)
  noting = nil
  local modules = {}
  for name, file in pairs(found) do
    modules[#modules + 1] = file
    if fresh then package.loaded[name] = nil end
  end
  for name, mod in pairs(hidden) do package.loaded[name] = mod end
  table.sort(modules)
  if not ok then return nil, path .. ": " .. t.msg, modules end
  if type(t) ~= "table" then return nil, path .. ": must return a table", modules end
  return t, nil, modules
end

-- `t` with renamed keys moved to their new names (the new key wins if both
-- are set) and renamed theme ids (a string theme or a pair's day / night)
-- replaced: copy, list of warnings, one per rename. Never mutates `t`.
function S.alias(t)
  local out, found = t, {}
  for _, old in ipairs(sorted_keys(S.ALIASES)) do
    if t[old] ~= nil then
      if out == t then out = copy(t) end
      local new = S.ALIASES[old]
      if out[new] == nil then out[new] = t[old] end
      out[old] = nil
      found[#found + 1] = ("'%s' is deprecated: use '%s'"):format(old, new)
    end
  end
  local function theme_id(key, id)
    local new = type(id) == "string" and S.THEME_ALIASES[id]
    if not new then return id end
    found[#found + 1] = ("'%s' %q is deprecated: use %q"):format(key, id, new)
    return new
  end
  local th = out.theme
  if type(th) == "string" and S.THEME_ALIASES[th] then
    if out == t then out = copy(t) end
    out.theme = theme_id("theme", th)
  elseif type(th) == "table" and (S.THEME_ALIASES[th.day] or S.THEME_ALIASES[th.night]) then
    if out == t then out = copy(t) end
    for _, mode in ipairs({ "day", "night" }) do out.theme[mode] = theme_id("theme." .. mode, th[mode]) end
  end
  return out, found
end

-- the user file layered over `cfg`: merged, user; nil, user, err if it
-- doesn't validate; nil, nil, err if it doesn't load; all nil if absent
-- 5th value: the module files it required (load_user)
local function user_layer(cfg, path, fresh)
  local user, err, modules = S.load_user(path, fresh)
  if not user then return nil, nil, err, nil, modules end
  local old
  user, old = S.alias(user)
  local merged = S.merge(cfg, user)
  err = S.validate(user, merged)
  if err then return nil, user, path .. ": " .. err, nil, modules end
  return merged, user, nil, old, modules
end

-- nil if the user file would load as resolve() loads it (or is absent),
-- else the error resolve() would skip it for (reload_on_save, #290); second
-- value: the module files it required, as saved now (#648)
function S.check_user(path)
  local _, _, err, _, modules = user_layer(S.merge(defaults), path, true)
  return err, modules
end


-- keys vimado_restart (MCP, dev tier) may layer over config.lua in a nested
-- session: what needs a restart to show, minus anything that runs a command
-- (power, terminal, editor, file_manager, screenshot_cmd), grants the agent more (mcp, ai),
-- rebinds keys (modkey) or writes outside the session (kitty)
S.RESTART_KEYS = { theme = true, density = true, long_press = true, max_lines = true, gutter = true,
  gutter_side = true, keyhint = true, global_ink = true, wallpaper_mode = true,
  wallpaper_images = true, wallpaper_sfx = true, wallpaper_ink_print = true,
  titlebars_on_tiled = true, show_registration = true, show_margin_notes = true,
  show_toast = true, battery = true, wibar = true, tasklist = true, titlebar = true, fold = true, zen = true,
  insets = true, layers = true }

-- nil if `over` may be vimado_restart's overlay on top of `cfg`, else the error
function S.restart_overlay(cfg, over)
  for _, k in ipairs(sorted_keys(over)) do
    if not S.RESTART_KEYS[k] then
      return ("'%s' can't be overlaid: set it in config.lua"):format(k)
    end
  end
  return S.validate(over, S.merge(cfg, over))
end

-- the overlay file (JSON, written by vimado_restart); nil, nil if there is none
function S.load_overlay(path)
  local f = io.open(path, "r")
  if not f then return nil, nil end
  local body = f:read("a")
  f:close()
  local t, _, err = require("vimado.vendor.dkjson").decode(body)
  if type(t) ~= "table" then return nil, path .. ": " .. tostring(err or "must hold a JSON object") end
  return t
end

-- ctx.root: the checkout dir (with trailing /); ctx.path: user file or nil;
-- ctx.overlay: vimado_restart's overlay (nested sessions only) or nil.
-- Returns the resolved config and a warning if the user file was skipped or
-- sets a deprecated key (S.DEPRECATED, dropped from the result).
-- Invalid opts raise: they come from code, so fail fast.
function S.resolve(opts, ctx)
  local cfg, warn, modules_loaded = S.merge(defaults), nil, nil
  -- a retired key is accepted and dropped: say so, wherever it was set
  local function renamed(where, old)
    for _, msg in ipairs(old) do
      warn = (warn and warn .. "\n" or "") .. where .. ": " .. msg
    end
  end
  local function retired(where, t)
    for _, k in ipairs(sorted_keys(S.DEPRECATED)) do
      if t[k] ~= nil then
        warn = (warn and warn .. "\n" or "") .. ("%s: '%s' is ignored: %s (ADR 0015)"):format(where, k, S.DEPRECATED_WHY[k])
      end
    end
  end

  if ctx.path then
    local merged, user, err, old, modules = user_layer(cfg, ctx.path)
    if err then warn = err .. " (user config skipped)" end
    if merged then cfg = merged; retired(ctx.path, user); renamed(ctx.path, old) end
    modules_loaded = modules
  end

  if ctx.overlay then
    local err = S.restart_overlay(cfg, ctx.overlay)
    if err then
      warn = (warn and warn .. "\n" or "") .. "vimado_restart overlay: " .. err .. " (overlay skipped)"
    else
      cfg = S.merge(cfg, ctx.overlay)
      cfg.overlaid = sorted_keys(ctx.overlay)
    end
  end

  if opts then
    local old
    opts, old = S.alias(opts)
    local merged = S.merge(cfg, opts)
    local err = S.validate(opts, merged)
    if err then error("vimado.setup: " .. err, 2) end
    retired("vimado.setup", opts)
    renamed("vimado.setup", old)
    cfg = merged
    -- setup{} opts win over the overlay: list only the keys still in effect
    if cfg.overlaid then
      local kept = {}
      for _, k in ipairs(cfg.overlaid) do if opts[k] == nil then kept[#kept + 1] = k end end
      cfg.overlaid = #kept > 0 and kept or nil
    end
  end

  for k in pairs(S.DEPRECATED) do cfg[k] = nil end
  if cfg.ai == true then cfg.ai = {} end
  -- the chat key follows modkey unless the user picked one
  if type(cfg.ai) == "table" and cfg.ai.keybinding == nil then cfg.ai.keybinding = { cfg.modkey, "g" } end
  if cfg.mcp == true then cfg.mcp = {} end
  if type(cfg.mcp) == "table" and cfg.mcp.allow == nil then cfg.mcp.allow = copy(mcp_policy.DEFAULT_ALLOW) end
  -- true stays true (the strip; vimado_state shows the knob as written), and so
  -- does { show = "always" }; a panel table gets its defaults
  if type(cfg.keyhint) == "table" then
    local kh = cfg.keyhint
    cfg.keyhint = kh.show == "always" or { show = kh.show or S.KEYHINT_DEFAULT_SHOW,
      timeout = kh.timeout or S.KEYHINT_TIMEOUT, key = kh.key or S.KEYHINT_KEY }
  end
  if cfg.modal == true then cfg.modal = {} end
  -- the entry key follows modkey unless the user picked one
  if type(cfg.modal) == "table" and cfg.modal.key == nil then cfg.modal.key = cfg.modkey .. "+semicolon" end
  if type(cfg.modal) == "table" and cfg.modal.reveal == nil then cfg.modal.reveal = S.MODAL_DEFAULTS.reveal end
  if type(cfg.modal) == "table" and cfg.modal.bar_edge == nil then cfg.modal.bar_edge = S.MODAL_DEFAULTS.bar_edge end
  -- a pair: theme_pair keeps it, theme is an id as everywhere else (day
  -- here; vimado/daynightsync.lua resolve() picks the mode in effect at start)
  if type(cfg.theme) == "table" then cfg.theme_pair, cfg.theme = cfg.theme, cfg.theme.day end
  cfg.root = ctx.root
  -- the config dir's modules config.lua required (#648): reload_on_save watches them
  cfg.user_modules = modules_loaded or {}
  return cfg, warn
end

-- the X modifiers a combo may name: Lock and Mod2 (NumLock) are
-- awful.key.ignore_modifiers, so "Mod2+x" would fire on a bare x
local MODIFIERS = { Shift = true, Control = true, Mod1 = true, Mod3 = true, Mod4 = true, Mod5 = true }
-- a combo's modifier, lower-cased -> X's spelling (#285): users write
-- "mod+shift+c" or "ctrl+x"; alt / super are Mod1 / Mod4 on stock layouts
local MODIFIER_NAMES = { ctrl = "Control", alt = "Mod1", super = "Mod4", win = "Mod4" }
for m in pairs(MODIFIERS) do MODIFIER_NAMES[m:lower()] = m end

-- keyhint (#220): false (off), true (the strip, always) or the panel's
-- trigger { show = "always" | "timeout" | "key" | "palette" (#511: the mode's keys
-- in the palette after timeout), timeout = ms, key = a mode
-- key name, as the keytables write it: "F1", "Control+h" }
S.KEYHINT_TIMEOUT = 600
S.KEYHINT_KEY = "F1"
S.KEYHINT_DEFAULT_SHOW = "timeout" -- a table without `show`
-- keys that type no character, so they may go without Control/Mod*
local BARE = { "^F%d+$", "^XF86%w+$", "^Print$", "^Pause$", "^Scroll_Lock$", "^Menu$", "^Insert$" }

local function bare_ok(key)
  for _, p in ipairs(BARE) do if key:match(p) then return true end end
  return false
end

S.KEYHINT_KEYS = { show = true, timeout = true, key = true }
S.KEYHINT_SHOW = { always = true, timeout = true, key = true, palette = true }
-- what every mode keeps for itself: Escape leaves, ? opens the mode palette
local MODE_RESERVED = { Escape = true, ["?"] = true, question = true }

-- a keyhint table -> nil, or the error naming the field
function S.check_keyhint(kh)
  for _, k in ipairs(sorted_keys(kh)) do
    if not S.KEYHINT_KEYS[k] then
      return ("unknown key 'keyhint.%s' (one of: key, show, timeout)"):format(k)
    end
  end
  if kh.show ~= nil and not S.KEYHINT_SHOW[kh.show] then
    return "'keyhint.show' must be one of: always, timeout, key, palette"
  end
  if kh.timeout ~= nil and (type(kh.timeout) ~= "number" or kh.timeout <= 0) then
    return "'keyhint.timeout' must be milliseconds > 0"
  end
  if kh.key ~= nil then
    local k = kh.key
    local ok = type(k) == "string" and k ~= "" and not MODE_RESERVED[k]
    if ok then
      local mods, key = modal.split(k)
      for _, m in ipairs(mods) do ok = ok and MODIFIERS[m] end
      ok = ok and key ~= "" and modal.keyname(mods, key) == k
      -- reserved in every mode, before its tables: a key that types (j,
      -- space, Shift+x) would be taken from every mode (review #241)
      local chord = false
      for _, m in ipairs(mods) do chord = chord or m ~= "Shift" end
      ok = ok and (chord or bare_ok(key))
    end
    if not ok then
      return "'keyhint.key' must be a mode key that types nothing: an F-key, or Control / Mod1 / Mod4 + a keysym, as \"F1\" or \"Mod4+h\", not Escape or ?"
    end
  end
end

-- "Mod4+Shift+semicolon" -> { "Mod4", "Shift" }, "semicolon"; nil, why for a bad combo.
-- With modkey, a "mod" modifier stands for it ("mod+Shift+j", ADR 0014).
-- Modifiers match in any case, plus ctrl / alt / super / win, and come back
-- in X's spelling; the keysym keeps its case (J is not j).
function S.key_combo(s, modkey)
  local usage = ("must be modifiers (%s) + a keysym, e.g. \"Mod4+semicolon\""):format(one_of(MODIFIERS))
  if type(s) ~= "string" then return nil, usage end
  local parts = {}
  for p in (s .. "+"):gmatch("([^+]*)%+") do parts[#parts + 1] = p end
  local key = table.remove(parts)
  if not key or key == "" or key:match("%s") then return nil, usage end
  local chord = false
  for i, m in ipairs(parts) do
    local low = m:lower()
    m = (modkey and low == "mod") and modkey or MODIFIER_NAMES[low]
    if not MODIFIERS[m] then return nil, usage end
    parts[i] = m
    chord = chord or m ~= "Shift"
  end
  -- a bare or Shift-only printable key would steal that character from every app
  if not chord and not bare_ok(key) then
    return nil, "needs Control or a Mod modifier unless it is an F-key, XF86 key, Print, Pause, Scroll_Lock, Menu or Insert"
  end
  return parts, key
end

-- the wallpaper: { mode, image (absolute path or nil), rotate (a table value's
-- wallrotate.spec, #289), stock (the image is vimado's bundled manga art, not the
-- user's: nahui shows its own theme picture instead, #491) }. A plain path may
-- still be a directory: the runtime stats it. Per-tag overrides went with the fixed tags (ADR 0015).
function S.wallpaper(cfg, home)
  local mode = cfg.wallpaper_mode
  local image = cfg.wallpaper_images[mode]
  if mode == "pattern" then image = nil end
  if type(image) == "table" then
    return { mode = mode, rotate = wallrotate.spec(image, home, cfg.root) }
  end
  local stock = image ~= nil and image == defaults.wallpaper_images[mode]
  if image then image = wallrotate.resolve(image, home, cfg.root) end
  return { mode = mode, image = image, stock = stock or nil }
end

-- keys an MCP agent may change in a running session (vimado_config_apply): the
-- vimado::config_changed handlers in vimado/init.lua re-apply exactly these
S.LIVE = { global_ink = true, wallpaper_mode = true,
           wallpaper_images = true, wallpaper_sfx = true, titlebars_on_tiled = true }

-- the live config `cfg` with `over` applied, and the sorted keys it sets; nil
-- and an error if a key needs a restart or the result doesn't validate.
function S.overlay(cfg, over)
  local keys = sorted_keys(over)
  for _, k in ipairs(keys) do
    if not S.LIVE[k] then return nil, ("'%s' needs a restart: set it in config.lua"):format(k) end
  end
  local merged = S.merge(cfg, over)
  local err = S.validate(over, merged)
  if err then return nil, err end
  return merged, keys
end

-- swap t's contents for src's, keeping the identity every module holds.
function S.replace(t, src)
  for k in pairs(t) do t[k] = nil end
  for k, v in pairs(src) do t[k] = v end
  return t
end

return S
