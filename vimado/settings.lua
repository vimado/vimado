-- vimado/settings.lua — resolve the live config: defaults < user file < setup opts.
-- Pure: no AwesomeWM requires.
local defaults = require("vimado.defaults")
local palette = require("vimado.palette")
local density = require("vimado.density")
local mcp_policy = require("vimado.mcp.policy")

local S = {}

-- keys a user may set that have no default value
-- keys: action id (an awful.key description) -> global combo | false (ADR 0014)
local OPTIONAL = { launcher_cmd = "string", screenshot_cmd = "string", keys = "table" }
-- keys that take more than one type; vimado.ai validates its own table,
-- mcp's is checked here (vimado.mcp.policy is pure)
local EITHER = { ai = { boolean = true, table = true }, mcp = { boolean = true, table = true },
  modal = { boolean = true, table = true } }
-- pre-design-system theme ids: fail with the new name (no silent alias)
local RENAMED_THEMES = { paper = "manga-kami", night = "manga-yoru" }

local function is_list(t) return type(t) == "table" and t[1] ~= nil end

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

-- value maps where `false` removes a key (`app_tags = { kitty = false }`
-- un-routes one app); everywhere else `false` is a plain value (a boolean knob).
local DROPPABLE = { app_tags = true, wallpaper_sfx_jp = true, wallpaper_images = true }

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

-- tags[i].layout: awesome's names (vimado.layouts maps them to suits)
S.LAYOUTS = { tile = true, tileleft = true, tilebottom = true, fair = true,
              fairh = true, spiral = true, dwindle = true, max = true }
-- the mockup's names, rejected with the awesome one rather than aliased
S.RENAMED = { master = "tile", bsp = "fairh", ["cols-2"] = "fair", mono = "max" }

-- a tag without a layout tiles, master on top of the stack on portrait screens
function S.tag_layout(t, portrait)
  return t.layout or (portrait and "tilebottom" or "tile")
end

-- nil if `over` (a partial config) is valid and `cfg` (it merged over the
-- lower layers) is consistent; else the first error, naming the key.
function S.validate(over, cfg)
  for _, k in ipairs(sorted_keys(over)) do
    local v = over[k]
    if EITHER[k] then
      if not EITHER[k][type(v)] then
        return ("'%s' must be a %s"):format(k, table.concat(sorted_keys(EITHER[k]), " or a "))
      end
    else
      local want = defaults[k] ~= nil and type(defaults[k]) or OPTIONAL[k]
      if not want then return ("unknown key '%s'"):format(k) end
      if type(v) ~= want then return ("'%s' must be a %s"):format(k, want) end
    end
  end

  if cfg.file_manager:match("^%s*$") then return "'file_manager' must not be empty" end

  if RENAMED_THEMES[cfg.theme] then
    return ("'theme' %q was renamed to %q"):format(cfg.theme, RENAMED_THEMES[cfg.theme])
  end
  if not density.valid(cfg.density) then
    return ("'density' must be one of: %s"):format(table.concat(density.NAMES, ", "))
  end
  if not palette.themes[cfg.theme] then
    return ("'theme' must be one of: %s"):format(one_of(palette.themes))
  end
  local inks = one_of(palette.ansi)
  if not palette.ansi[cfg.global_ink] then
    return ("'global_ink' must be one of: %s"):format(inks)
  end

  if not is_list(cfg.tags) or #cfg.tags > 9 then return "'tags' must list 1..9 tags" end
  for i, t in ipairs(cfg.tags) do
    if type(t) ~= "table" then return ("'tags[%d]' must be a table"):format(i) end
    for _, f in ipairs{ "name", "ink" } do
      if type(t[f]) ~= "string" then return ("'tags[%d].%s' must be a string"):format(i, f) end
    end
    if t.layout ~= nil then
      if type(t.layout) ~= "string" then return ("'tags[%d].layout' must be a string"):format(i) end
      if S.RENAMED[t.layout] then
        return ("'tags[%d].layout' '%s' was renamed: use %s"):format(i, t.layout, S.RENAMED[t.layout])
      end
      if not S.LAYOUTS[t.layout] then
        return ("'tags[%d].layout' must be one of: %s"):format(i, one_of(S.LAYOUTS))
      end
    end
    if not palette.ansi[t.ink] then return ("'tags[%d].ink' must be one of: %s"):format(i, inks) end
    local wall = t.wallpaper
    if wall ~= nil then
      if type(wall) ~= "table" or not S.WALL_MODES[wall.mode] then
        return ("'tags[%d].wallpaper.mode' must be one of: %s"):format(i, one_of(S.WALL_MODES))
      end
      if wall.image ~= nil and type(wall.image) ~= "string" then
        return ("'tags[%d].wallpaper.image' must be a string"):format(i)
      end
    end
  end

  if not S.WALL_MODES[cfg.wallpaper_mode] then
    return ("'wallpaper_mode' must be one of: %s"):format(one_of(S.WALL_MODES))
  end
  for _, mode in ipairs(sorted_keys(cfg.wallpaper_images)) do
    if mode ~= "panel" and mode ~= "full" then
      return ("'wallpaper_images.%s': only panel and full take an image"):format(mode)
    end
    if type(cfg.wallpaper_images[mode]) ~= "string" then
      return ("'wallpaper_images.%s' must be a string"):format(mode)
    end
  end

  -- only the routes this layer sets: inherited ones past a shorter tag
  -- list are pruned by resolve(), not blamed on the user
  for _, app in ipairs(sorted_keys(over.app_tags or {})) do
    local idx = over.app_tags[app]
    if idx ~= false and (type(idx) ~= "number" or idx % 1 ~= 0 or idx < 1 or idx > #cfg.tags) then
      return ("'app_tags.%s' must be a tag index 1..%d"):format(app, #cfg.tags)
    end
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
  if type(cfg.mcp) == "table" then
    local err = mcp_policy.validate(cfg.mcp)
    if err then return err end
  end
  if type(cfg.modal) == "table" then
    for _, k in ipairs(sorted_keys(cfg.modal)) do
      if k ~= "key" then return ("unknown key 'modal.%s' (one of: key)"):format(k) end
    end
    if cfg.modal.key ~= nil then
      local ok, why = S.key_combo(cfg.modal.key)
      if not ok then return "'modal.key' " .. why end
    end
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
    if v ~= false then
      local ok, why = S.key_combo(v, cfg.modkey)
      if not ok then return ("'keys[%q]' %s, or false"):format(id, why) end
    end
  end
  for word, kana in pairs(cfg.wallpaper_sfx_jp) do
    if type(kana) ~= "string" then
      return ("'wallpaper_sfx_jp[%q]' must be a string"):format(tostring(word))
    end
  end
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

-- the table a user file returns; nil, nil if it doesn't exist; nil, err if
-- it doesn't load, raises or returns something else.
function S.load_user(path)
  local f = io.open(path, "r")
  if not f then return nil, nil end
  f:close()
  local chunk, err = loadfile(path)
  if not chunk then return nil, err end
  local ok, t = pcall(chunk)
  if not ok then return nil, path .. ": " .. tostring(t) end
  if type(t) ~= "table" then return nil, path .. ": must return a table" end
  return t
end


-- keys vimado_restart (MCP, dev tier) may layer over config.lua in a nested
-- session: what needs a restart to show, minus anything that runs a command
-- (power, terminal, editor, file_manager, screenshot_cmd), grants the agent more (mcp, ai),
-- rebinds keys (modkey) or writes outside the session (kitty)
S.RESTART_KEYS = { theme = true, density = true, tags = true, app_tags = true, aux_bar = true,
  keyhint = true, tag_inks = true, global_ink = true, wallpaper_mode = true,
  wallpaper_images = true, wallpaper_sfx = true, wallpaper_ink_print = true,
  titlebars_on_tiled = true, show_registration = true, show_margin_notes = true,
  show_toast = true, battery = true, wibar = true }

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
-- Returns the resolved config and a warning if the user file was skipped.
-- Invalid opts raise: they come from code, so fail fast.
function S.resolve(opts, ctx)
  local cfg, warn = S.merge(defaults), nil

  if ctx.path then
    local user, err = S.load_user(ctx.path)
    if user then
      local merged = S.merge(cfg, user)
      err = S.validate(user, merged)
      if err then err = ctx.path .. ": " .. err else cfg = merged end
    end
    if err then warn = err .. " (user config skipped)" end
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
    local merged = S.merge(cfg, opts)
    local err = S.validate(opts, merged)
    if err then error("vimado.setup: " .. err, 2) end
    cfg = merged
    -- setup{} opts win over the overlay: list only the keys still in effect
    if cfg.overlaid then
      local kept = {}
      for _, k in ipairs(cfg.overlaid) do if opts[k] == nil then kept[#kept + 1] = k end end
      cfg.overlaid = #kept > 0 and kept or nil
    end
  end

  for app, idx in pairs(cfg.app_tags) do
    if idx > #cfg.tags then cfg.app_tags[app] = nil end
  end
  if cfg.ai == true then cfg.ai = {} end
  -- the chat key follows modkey unless the user picked one
  if type(cfg.ai) == "table" and cfg.ai.keybinding == nil then cfg.ai.keybinding = { cfg.modkey, "g" } end
  if cfg.mcp == true then cfg.mcp = {} end
  if type(cfg.mcp) == "table" and cfg.mcp.allow == nil then cfg.mcp.allow = copy(mcp_policy.DEFAULT_ALLOW) end
  if cfg.modal == true then cfg.modal = {} end
  -- the entry key follows modkey unless the user picked one
  if type(cfg.modal) == "table" and cfg.modal.key == nil then cfg.modal.key = cfg.modkey .. "+semicolon" end
  cfg.root = ctx.root
  return cfg, warn
end

-- the X modifiers a combo may name: Lock and Mod2 (NumLock) are
-- awful.key.ignore_modifiers, so "Mod2+x" would fire on a bare x
local MODIFIERS = { Shift = true, Control = true, Mod1 = true, Mod3 = true, Mod4 = true, Mod5 = true }
-- keys that type no character, so they may go without Control/Mod*
local BARE = { "^F%d+$", "^XF86%w+$", "^Print$", "^Pause$", "^Scroll_Lock$", "^Menu$", "^Insert$" }

local function bare_ok(key)
  for _, p in ipairs(BARE) do if key:match(p) then return true end end
  return false
end

-- "Mod4+Shift+semicolon" -> { "Mod4", "Shift" }, "semicolon"; nil, why for a bad combo.
-- With modkey, a "mod" modifier stands for it ("mod+Shift+j", ADR 0014).
function S.key_combo(s, modkey)
  local usage = ("must be modifiers (%s) + a keysym, e.g. \"Mod4+semicolon\""):format(one_of(MODIFIERS))
  if type(s) ~= "string" then return nil, usage end
  local parts = {}
  for p in (s .. "+"):gmatch("([^+]*)%+") do parts[#parts + 1] = p end
  local key = table.remove(parts)
  if not key or key == "" or key:match("%s") then return nil, usage end
  if modkey then
    for i, m in ipairs(parts) do if m == "mod" then parts[i] = modkey end end
  end
  local chord = false
  for _, m in ipairs(parts) do
    if not MODIFIERS[m] then return nil, usage end
    chord = chord or m ~= "Shift"
  end
  -- a bare or Shift-only printable key would steal that character from every app
  if not chord and not bare_ok(key) then
    return nil, "needs Control or a Mod modifier unless it is an F-key, XF86 key, Print, Pause, Scroll_Lock, Menu or Insert"
  end
  return parts, key
end

-- the wallpaper for tag `index`: its own override, else the screen default.
-- Returns { mode, image (absolute path or nil), custom (tag override?) }.
function S.wallpaper(cfg, index, home)
  local tdef = cfg.tags[index]
  local own = tdef and tdef.wallpaper
  local mode = own and own.mode or cfg.wallpaper_mode
  local image = own and own.image or cfg.wallpaper_images[mode]
  if mode == "pattern" then image = nil end
  if image then
    if image:sub(1, 2) == "~/" then
      image = (home or "~") .. image:sub(2)
    elseif image:sub(1, 1) ~= "/" then
      image = cfg.root .. image
    end
  end
  return { mode = mode, image = image, custom = own ~= nil }
end

-- keys an MCP agent may change in a running session (vimado_config_apply): the
-- vimado::config_changed handlers in vimado/init.lua re-apply exactly these
S.LIVE = { global_ink = true, tag_inks = true, tags = true, wallpaper_mode = true,
           wallpaper_images = true, wallpaper_sfx = true, titlebars_on_tiled = true }

-- the live config `cfg` with `over` applied, and the sorted keys it sets; nil
-- and an error if a key needs a restart or the result doesn't validate.
-- `tags` is the whole list (lists replace whole): same count and names.
function S.overlay(cfg, over)
  local keys = sorted_keys(over)
  for _, k in ipairs(keys) do
    if not S.LIVE[k] then return nil, ("'%s' needs a restart: set it in config.lua"):format(k) end
  end
  local merged = S.merge(cfg, over)
  local err = S.validate(over, merged)
  if err then return nil, err end
  if over.tags then
    if #over.tags ~= #cfg.tags then
      return nil, ("'tags' needs a restart to change the tag count (%d)"):format(#cfg.tags)
    end
    for i, t in ipairs(over.tags) do
      if t.name ~= cfg.tags[i].name then return nil, ("'tags[%d].name' needs a restart"):format(i) end
    end
  end
  return merged, keys
end

-- live add_tag/delete_tag (MCP): the new tags list and app_tags of `cfg`,
-- validated like the startup; nil and an error otherwise. The live table is
-- untouched: the caller swaps them in once the screens agree.
function S.tags_add(cfg, def)
  if #cfg.tags >= 9 then return nil, "vimado has 9 tags already (mod+1..9)" end
  for _, t in ipairs(cfg.tags) do
    if t.name == def.name then return nil, ("a tag named '%s' exists"):format(tostring(def.name)) end
  end
  local tags = copy(cfg.tags)
  tags[#tags + 1] = { name = def.name, ink = def.ink or cfg.global_ink, layout = def.layout }
  local err = S.validate({ tags = tags }, S.merge(cfg, { tags = tags }))
  if err then return nil, err end
  return tags, copy(cfg.app_tags)
end

-- where tag `idx` lands once tag `removed` is gone: nil for the removed one
function S.retag(idx, removed)
  if idx == removed then return nil end
  return idx > removed and idx - 1 or idx
end

function S.tags_remove(cfg, i)
  if not cfg.tags[i] then return nil, "no tag " .. tostring(i) end
  if #cfg.tags == 1 then return nil, "the last tag can't go" end
  local tags = copy(cfg.tags)
  table.remove(tags, i)
  local app_tags = {}
  for app, idx in pairs(cfg.app_tags) do app_tags[app] = S.retag(idx, i) end
  return tags, app_tags
end

-- swap t's contents for src's, keeping the identity every module holds.
function S.replace(t, src)
  for k in pairs(t) do t[k] = nil end
  for k, v in pairs(src) do t[k] = v end
  return t
end

return S
