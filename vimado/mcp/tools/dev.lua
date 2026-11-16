-- vimado/mcp/tools/dev.lua — the `dev` tier: tools that reshape the session for
-- testing vimado. Served only when config.mcp.allow names them AND awesome runs
-- nested (VIMADO_NESTED=1, set by bin/test-xephyr.sh and the integration
-- harness): see vimado.mcp.policy.allowed_set.
local schema = require("vimado.mcp.schema")
local transport = require("vimado.mcp.transport")
local settings = require("vimado.settings")
local config = require("vimado.config")
local keymap = require("vimado.mcp.keymap")

local RESTART_KEYS = {}
for k in pairs(settings.RESTART_KEYS) do RESTART_KEYS[#RESTART_KEYS + 1] = k end
table.sort(RESTART_KEYS)

local SPAWN_TIMEOUT = 5  -- s: xterm maps well within it
local KEY_GAP = 0.1      -- s between combos: focus and tag history settle

-- the client keys a rule hands out (list_keys reads the same)
local function rule_keys()
  local out = {}
  for _, r in ipairs(require("awful").rules.rules) do
    local ks = r.properties and r.properties.keys
    for _, k in ipairs(type(ks) == "table" and ks or {}) do out[#out + 1] = k end
  end
  return out
end

-- the first key object in `objs` for normalised `combo`
local function key_object(objs, combo, ignore)
  for _, k in ipairs(objs or {}) do
    if keymap.combo(k.modifiers, k.key, ignore) == combo then return k end
  end
end

local function pause(s)
  coroutine.yield(function(done) require("gears").timer.start_new(s, function() done() end) end)
end

local RESTART_DELAY = 0.5  -- s: the reply goes out before awesome execs itself

-- write `t` as JSON to `path`: atomic (Gio writes a temp file and renames)
-- and 0600 (PRIVATE), in vimado's 0700 socket dir. REPLACE_DESTINATION: replace
-- a symlink at `path` instead of writing through it, and drop an existing
-- file's mode instead of keeping it
local function write_json(path, t)
  local Gio = require("lgi").Gio
  local ok, err = Gio.File.new_for_path(path):replace_contents(
    require("vimado.vendor.dkjson").encode(t), nil, false, { "PRIVATE", "REPLACE_DESTINATION" })
  return ok, err
end

local ENOENT = 2

-- xrandr's stderr minus Xephyr's harmless gamma noise
local function xrandr_error(err)
  local lines = {}
  for l in tostring(err or ""):gmatch("[^\n]+") do
    if not l:find("gamma", 1, true) then lines[#lines + 1] = l end
  end
  return transport.clip(table.concat(lines, "; "), 300)
end

return {
  {
    name = "set_screen_size",
    description = "Resize the nested X screen (xrandr -s), to test the bars' breakpoints and "
      .. "orientation. The size must be a mode the server lists (Xephyr: 1600x1200, 1280x1024, "
      .. "1024x768, 800x600, 480x640...); the error names the problem otherwise. Read the new "
      .. "geometry back with list_screens.",
    inputSchema = schema.object({
      width = { type = "integer", minimum = 160, maximum = 7680 },
      height = { type = "integer", minimum = 160, maximum = 4320 },
    }, { "width", "height" }),
    handler = function(args)
      local size = ("%dx%d"):format(args.width, args.height)
      local r = coroutine.yield(function(done)
        local pid = require("awful").spawn.easy_async({ "xrandr", "-s", size }, function(_, err, _, code)
          done({ code = code, err = err })
        end)
        -- not started (no xrandr): the callback never runs, so answer now
        if type(pid) ~= "number" then done({ code = -1, err = tostring(pid) }) end
      end)
      if r.code ~= 0 then
        return { ok = false, error = ("xrandr -s %s failed: %s"):format(size, xrandr_error(r.err)) }
      end
      return { ok = true, result = { width = args.width, height = args.height } }
    end,
  },  {
    name = "vimado_restart",
    description = "Restart awesome (like mod+ctrl+r) with an overlay layered over config.lua, "
      .. "for keys that need a restart: theme, density, tags (the list), aux_bar, keyhint and "
      .. "the other looks (" .. table.concat(RESTART_KEYS, ", ") .. "). Nothing that runs a command or "
      .. "grants tools. Kept in $XDG_RUNTIME_DIR for this display until the next "
      .. "vimado_restart (without overlay: back to config.lua alone) or logout; config.lua is "
      .. "never written. The MCP connection drops: reconnect, then vimado_state.overlay lists the "
      .. "overlay's keys in effect.",
    inputSchema = schema.object({ overlay = { type = "object" } }),
    handler = function(args)
      local over = args.overlay
      if over and next(over) == nil then over = nil end
      if over then
        -- against what the restart will layer it on (defaults < config.lua),
        -- not the live config: vimado_config_apply and add_tag change that, and
        -- an overlay valid only there would be dropped at startup
        local base = settings.resolve(nil, { root = config.root, path = settings.user_path(os.getenv) })
        local err = settings.restart_overlay(base, over)
        if err then return { ok = false, error = err } end
      end
      local path, err = transport.overlay_path(os.getenv)
      if not path then return { ok = false, error = err } end
      if over then
        local ok, werr = write_json(path, over)
        if not ok then return { ok = false, error = "can't write the overlay: " .. tostring(werr) } end
      else
        local ok, rerr, code = os.remove(path)
        if not ok and code ~= ENOENT then  -- none yet is fine
          return { ok = false, error = "can't remove the overlay: " .. tostring(rerr) }
        end
      end
      require("gears").timer.start_new(RESTART_DELAY, function() awesome.restart() end)
      local keys = {}
      for k in pairs(over or {}) do keys[#keys + 1] = k end
      table.sort(keys)
      return { ok = true, result = { restarting = true, overlay = keys } }
    end,
  },  {
    name = "spawn_test_client",
    description = "Open a dummy window with a chosen WM_CLASS (an xterm that runs nothing: "
      .. "no shell to type into), to test rules, app_tags routing, urgent and floating "
      .. "borders, titlebars. Answers once vimado manages it, with its window id; close it with "
      .. "send_keys (the close binding) while it has focus. send_keys runs client bindings "
      .. "only on these windows.",
    inputSchema = schema.object({
      class = { type = "string", minLength = 1, maxLength = 64, description = "WM_CLASS class (and instance)" },
      name = { type = "string", maxLength = 80, description = "window title (default: class)" },
      floating = { type = "boolean" },
      urgent = { type = "boolean" },
    }, { "class" }),
    handler = function(args)
      if not args.class:match("^[%w][%w_.%-]*$") then
        return { ok = false, error = "class starts with a letter or digit, then letters, digits, _ . -" }
      end
      local argv = { "xterm", "-class", args.class, "-name", args.class,
        "-T", args.name or args.class, "-hold", "-e", "true" }
      local c = coroutine.yield(function(done)
        local awful, gears = require("awful"), require("gears")
        local pid, timer, on_manage
        local function finish(v)
          if not on_manage then return end
          client.disconnect_signal("manage", on_manage)
          on_manage = nil
          if timer then timer:stop() end
          done(v)
        end
        on_manage = function(k) if k.pid == pid then finish(k) end end
        client.connect_signal("manage", on_manage)
        pid = awful.spawn(argv, false)
        if type(pid) ~= "number" then return finish({ err = tostring(pid) }) end
        timer = gears.timer.start_new(SPAWN_TIMEOUT, function() finish({ err = "no window within 5 s" }) end)
      end)
      if c.err then return { ok = false, error = "spawn_test_client: " .. transport.clip(c.err, 200) } end
      c.vimado_test = true
      if args.floating ~= nil then c.floating = args.floating end
      if args.urgent then c.urgent = true end
      local tags = {}
      for _, t in ipairs(c:tags()) do tags[#tags + 1] = t.name end
      return { ok = true, result = { id = c.window, class = c.class, tags = tags,
        floating = c.floating, urgent = c.urgent or false } }
    end,
  },
  {
    name = "send_keys",
    description = "Run vimado keybindings by combo, as list_keys prints them (Mod4+#11 = "
      .. "mod+2), one after another: the binding's own callback runs; no X key events are "
      .. "sent, so nothing reaches an app, a prompt or a keygrabber. Only an allow-list runs: "
      .. "view changes (tags, layouts, screens, the bars) anytime; bindings that act on or "
      .. "pick a window only while a spawn_test_client window has focus (checked before each "
      .. "combo). Refused: launchers, media, vimado AI, restart/quit, combos bound twice, and "
      .. "anything unlisted. Mod+Space leaves the layout "
      .. "switcher up: vimado_ui layoutswitcher hide. Use xdotool -d :N for the X key path.",
    inputSchema = schema.object({
      keys = { type = "array", maxItems = 10, items = { type = "string", minLength = 1 } },
    }, { "keys" }),
    handler = function(args)
      local awful = require("awful")
      local ignore = awful.key.ignore_modifiers
      local sent = {}
      for i, s in ipairs(args.keys) do
        local function fail(msg)
          return { ok = false, error = ("keys[%d] %s (%d sent before it)"):format(i, msg, #sent) }
        end
        local combo, perr = keymap.parse(s, ignore)
        if not combo then return fail(perr) end
        local recs, conflict = keymap.find(awful.key.hotkeys, combo, root.keys(), rule_keys(), ignore)
        local c = client.focus
        local err = keymap.send_refusal(combo, recs, conflict, c ~= nil and c.vimado_test == true)
        if err then return fail(err) end
        -- not a conflict: one record, in one scope
        local rec = recs[1]
        local key, target
        if rec.scope == "client" then
          key, target = key_object(c:keys(), combo, ignore), c
        else
          key = key_object(root.keys(), combo, ignore)
        end
        if not key then return fail(combo .. " is not installed here") end
        key:emit_signal("press", target)
        key:emit_signal("release", target)
        sent[#sent + 1] = { combo = combo, description = rec.description }
        if i < #args.keys then pause(KEY_GAP) end
      end
      return { ok = true, result = { sent = sent } }
    end,
  },
}
