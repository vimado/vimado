-- vimado/mcp/tools/dev.lua — the `dev` tier: tools that reshape the session for
-- testing vimado. Served only when config.mcp.allow names them AND awesome runs
-- nested (VIMADO_NESTED=1, set by bin/test-xephyr.sh and the integration
-- harness): see vimado.mcp.policy.allowed_set.
local schema = require("vimado.mcp.schema")
local transport = require("vimado.mcp.transport")
local settings = require("vimado.settings")
local config = require("vimado.config")
local keymap = require("vimado.mcp.keymap")
local imgdiff = require("vimado.mcp.imgdiff")
local grab = require("vimado.mcp.grab")
local policy = require("vimado.mcp.policy")
local compat = require("vimado.compat")

local RESTART_KEYS = {}
for k in pairs(settings.RESTART_KEYS) do RESTART_KEYS[#RESTART_KEYS + 1] = k end
table.sort(RESTART_KEYS)

local SPAWN_TIMEOUT = 5  -- s: xterm maps well within it
local KEY_GAP = 0.1      -- s between combos: focus and tag history settle

-- the client keys a rule hands out (list_keys reads the same)
local function rule_keys()
  local out = {}
  for _, r in ipairs(compat.rules()) do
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

local diff_seq = 0  -- screenshot_diff's per-call file names

local function exists(path)
  local f = io.open(path, "r")
  if f then f:close() end
  return f ~= nil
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

-- xrandr's (or wlr-randr's) stderr minus Xephyr's harmless gamma noise
local function randr_error(err)
  local lines = {}
  for l in tostring(err or ""):gmatch("[^\n]+") do
    if not l:find("gamma", 1, true) then lines[#lines + 1] = l end
  end
  return transport.clip(table.concat(lines, "; "), 300)
end

-- run a randr argv from a handler (yields): nil, or the error to report
local function randr(argv)
  local r = coroutine.yield(function(done)
    local pid = require("awful").spawn.easy_async(argv, function(_, err, _, code)
      done({ code = code, err = err })
    end)
    -- not started (not installed): the callback never runs, so answer now
    if type(pid) ~= "number" then done({ code = -1, err = tostring(pid) }) end
  end)
  if r.code ~= 0 then return ("%s failed: %s"):format(table.concat(argv, " "), randr_error(r.err)) end
end

-- fake_screen on somewm, through real headless outputs (#402): its
-- screen.fake_remove leaves the removed screen's wiboxes raising "invalid
-- object" on every later Clay commit (v2.1.0, its stock rc too), while an
-- output turned off goes the way an unplugged monitor does
local function somewm_screen(args)
  if args.action == "add" then
    -- somewm's test hook: a headless output, on the headless or multi backend
    local ok, name = pcall(awesome._test_add_output, args.width, args.height)
    if not ok or type(name) ~= "string" then
      return { ok = false, error = "somewm can't add a headless output here: " .. tostring(name) }
    end
    local o = output.get_by_name(name)
    -- a placed output makes wlroots re-place the auto-placed ones: pin
    -- the others where they are, so only the new screen moves
    for other in output do
      if other ~= o and other.enabled and other.screen then
        local g = other.screen.geometry
        other.position = { x = g.x, y = g.y }
      end
    end
    o.position = { x = args.x, y = args.y }
    return { ok = true, result = { screen = o.screen.index, count = screen.count() } }
  end
  local s = screen[args.screen]
  local name = s.outputs[1] and s.outputs[1].name
  if not name then return { ok = false, error = ("screen %d has no output"):format(args.screen) } end
  if args.action == "resize" then
    local err = randr({ "wlr-randr", "--output", name, "--custom-mode", ("%dx%d"):format(args.width, args.height),
      "--pos", ("%d,%d"):format(args.x, args.y) })
    if err then return { ok = false, error = err } end
    return { ok = true, result = { screen = s.index, count = screen.count() } }
  end
  output.get_by_name(name).enabled = false
  return { ok = true, result = { count = screen.count() } }
end

return {
  {
    name = "set_screen_size",
    description = "Resize the nested screen, to test the bars' breakpoints and orientation. On X "
      .. "xrandr -s: the size must be a mode the server lists (Xephyr: 1600x1200, 1280x1024, "
      .. "1024x768, 800x600, 480x640...); the error names the problem otherwise. On somewm "
      .. "wlr-randr gives the primary screen's output a custom mode of that size (any size; "
      .. "the screen is the mode over the output's scale). Read the new geometry back with "
      .. "list_screens.",
    inputSchema = schema.object({
      width = { type = "integer", minimum = 160, maximum = 7680 },
      height = { type = "integer", minimum = 160, maximum = 4320 },
    }, { "width", "height" }),
    handler = function(args)
      local size = ("%dx%d"):format(args.width, args.height)
      local argv = { "xrandr", "-s", size }
      if compat.somewm then
        -- somewm's output.mode takes only a listed mode, and headless or
        -- nested outputs list none (#399, #402): a custom mode, through
        -- wlr-output-management
        local o = screen.primary.outputs[1]
        if not o then return { ok = false, error = "the primary screen has no output" } end
        argv = { "wlr-randr", "--output", o.name, "--custom-mode", size }
      end
      local err = randr(argv)
      if err then return { ok = false, error = err } end
      return { ok = true, result = { width = args.width, height = args.height } }
    end,
  },  {
    name = "vimado_restart",
    description = "Restart awesome (like ZR, mod+shift+z R) with an overlay layered over config.lua, "
      .. "for keys that need a restart: theme, density, tags (the list), gutter, keyhint and "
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
      .. "no shell to type into), to test rules, line labels, urgent and floating "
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
          client.disconnect_signal(compat.signal("manage"), on_manage)
          on_manage = nil
          if timer then timer:stop() end
          done(v)
        end
        on_manage = function(k) if k.pid == pid then finish(k) end end
        client.connect_signal(compat.signal("manage"), on_manage)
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
      return { ok = true, result = { id = compat.client_id(c), class = c.class, tags = tags,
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
        local recs, conflict = keymap.find(compat.hotkeys(), combo, compat.root_keys(), rule_keys(), ignore)
        local c = client.focus
        local err = keymap.send_refusal(combo, recs, conflict, c ~= nil and c.vimado_test == true)
        if err then return fail(err) end
        -- not a conflict: one record, in one scope
        local rec = recs[1]
        local key, target
        if rec.scope == "client" then
          key, target = key_object(c:keys(), combo, ignore), c
        else
          key = key_object(compat.root_keys(), combo, ignore)
        end
        if not key then return fail(combo .. " is not installed here") end
        key:emit_signal("press", target)
        key:emit_signal("release", target)
        sent[#sent + 1] = { combo = combo, description = rec.description }
        if i < #args.keys then pause(KEY_GAP) end
      end
      return { ok = true, result = { sent = sent } }
    end,
  },  {
    name = "screenshot_diff",
    description = "Compare a capture (target as in screenshot) with a baseline and return the "
      .. "changed fraction (ImageMagick compare, fuzz " .. imgdiff.FUZZ .. ") and the diff image "
      .. "(changes in red). baseline: screens/<file>.png, a bin/capture-ui.sh capture under "
      .. "docs/screens (their state: theme, size, windows; match it with vimado_restart and "
      .. "set_screen_size), or snap/<name>, a capture saved earlier with save: <name>. Sizes "
      .. "must match. save alone just stores the snapshot. Shows the nested screen's pixels.",
    inputSchema = schema.object({
      target = { type = "string", enum = { "screen", "wibar", "sidebar", "window" } },
      id = { type = "integer", minimum = 1, description = "window id (list_windows), for target window" },
      screen = { type = "integer", minimum = 1 },
      baseline = { type = "string" },
      save = { type = "string", description = "store this capture as snap/<save>" },
    }, { "target" }),
    handler = function(args)
      if not (args.baseline or args.save) then return { ok = false, error = "give baseline, save, or both" } end
      local base
      if args.baseline then
        local b, err = imgdiff.parse_baseline(args.baseline)
        if not b then return { ok = false, error = err } end
        base = b
      end
      if args.save then
        local err = imgdiff.check_snap(args.save)
        if err then return { ok = false, error = err } end
      end
      local dir, derr = transport.diff_dir(os.getenv)
      if not dir then return { ok = false, error = derr } end
      local g, lerr = grab.lib()
      if not g then return { ok = false, error = lerr } end
      g.GLib.mkdir_with_parents(dir, tonumber("700", 8))
      local base_path
      if base then
        base_path = base.kind == "screens" and (config.root .. "docs/screens/" .. base.rel)
          or (dir .. "/snap-" .. base.rel .. ".png")
        if not exists(base_path) then return { ok = false, error = "no baseline " .. args.baseline } end
      end

      local snap = args.save and (dir .. "/snap-" .. args.save .. ".png")
      if snap and not exists(snap) then
        local names = {}
        local e = require("lgi").Gio.File.new_for_path(dir):enumerate_children("standard::name", "NONE")
        for info in function() return e:next_file() end do names[#names + 1] = info:get_name() end
        if imgdiff.count_snaps(names) >= imgdiff.MAX_SNAPS then
          return { ok = false, error = ("%d snapshots already: save over an old name"):format(imgdiff.MAX_SNAPS) }
        end
      end

      local r, terr = grab.target_rect(args)
      if not r then return { ok = false, error = terr } end
      local pb, cerr = grab.capture(r)
      if not pb then return { ok = false, error = cerr } end
      local size = { width = math.floor(pb.width), height = math.floor(pb.height) }
      local function save_snap()
        if snap and not pb:savev(snap, "png", {}, {}) then return "can't store snapshot " .. args.save end
      end
      if not base then
        local serr = save_snap()
        if serr then return { ok = false, error = serr } end
        return { ok = true, result = { saved = "snap/" .. args.save, size = size } }
      end

      local _, bw, bh = g.GdkPixbuf.Pixbuf.get_file_info(base_path)
      -- gdk-pixbuf answers -1x-1 (or nothing) for a file it can't read as an image
      if not bw or bw < 1 then return { ok = false, error = args.baseline .. " is not an image" } end
      if bw ~= pb.width or bh ~= pb.height then
        return { ok = false, error = ("sizes differ: capture %dx%d, %s %dx%d"):format(pb.width, pb.height,
          args.baseline, bw, bh) }
      end
      -- per call: two agents may diff at once, and a stale diff must never answer
      diff_seq = diff_seq + 1
      local cur, diff = ("%s/current-%d.png"):format(dir, diff_seq), ("%s/diff-%d.png"):format(dir, diff_seq)
      if not pb:savev(cur, "png", {}, {}) then return { ok = false, error = "can't store the capture" } end
      local res = coroutine.yield(function(done)
        local pid = require("awful").spawn.easy_async({ "magick", "compare", "-metric", "AE",
          "-fuzz", imgdiff.FUZZ, base_path, cur, diff }, function(_, err, _, code)
          done({ err = err, code = code })
        end)
        if type(pid) ~= "number" then done({ code = -1, err = "needs ImageMagick 7 (magick): " .. tostring(pid) }) end
      end)
      local dpb = exists(diff) and g.GdkPixbuf.Pixbuf.new_from_file(diff) or nil
      os.remove(cur)
      os.remove(diff)
      local fraction, perr = imgdiff.parse_compare(res.err, res.code, pb.width, pb.height)
      if not fraction then return { ok = false, error = transport.clip(perr, 300) } end
      -- saved only now: save = baseline's name would otherwise compare the capture with itself
      local serr = save_snap()
      if serr then return { ok = false, error = serr } end
      local summary = { baseline = args.baseline, fraction = fraction, size = size,
        saved = args.save and "snap/" .. args.save or nil }
      local content = { { type = "text", text = require("vimado.vendor.dkjson").encode(summary) } }
      -- the diff image is screen pixels: only where screenshot is granted
      if policy.shows_pixels(config.mcp) then
        local data = dpb and grab.png64(dpb)
        if not data then return { ok = false, error = "magick wrote no diff image" } end
        table.insert(content, 1, { type = "image", mimeType = "image/png", data = data })
      end
      return { ok = true, content = content }
    end,
  },
  {
    name = "fake_screen",
    description = "Add, remove or resize a screen, to test multi-head and screen add/remove in a "
      .. "nested session. On X awesome's screen.fake_add / fake_remove / fake_resize; it sticks "
      .. "only without RandR (bin/test-xephyr.sh -m): with RandR, awesome rescans and undoes it. "
      .. "On somewm real outputs: add a headless output (headless or multi backend only), remove "
      .. "turns its output off, resize gives it a custom mode and position (wlr-randr). The "
      .. "last screen is never removed. Read the result back with list_screens.",
    inputSchema = schema.object({
      action = { type = "string", enum = { "add", "remove", "resize" } },
      screen = { type = "integer", minimum = 1, description = "remove / resize: its index" },
      x = { type = "integer", minimum = 0, maximum = 7680 },
      y = { type = "integer", minimum = 0, maximum = 4320 },
      width = { type = "integer", minimum = 160, maximum = 7680 },
      height = { type = "integer", minimum = 160, maximum = 4320 },
    }, { "action" }),
    handler = function(args)
      local geo = args.action ~= "remove"
      if geo and not (args.x and args.y and args.width and args.height) then
        return { ok = false, error = args.action .. " needs x, y, width and height" }
      end
      if args.action ~= "add" then
        if not args.screen then return { ok = false, error = args.action .. " needs screen" } end
        if args.screen > screen.count() then return { ok = false, error = "no screen " .. args.screen } end
        if args.action == "remove" and screen.count() == 1 then
          return { ok = false, error = "won't remove the last screen" }
        end
      end
      if compat.somewm then return somewm_screen(args) end
      if args.action == "add" then
        local s = screen.fake_add(args.x, args.y, args.width, args.height)
        return { ok = true, result = { screen = s.index, count = screen.count() } }
      end
      local s = screen[args.screen]
      if args.action == "resize" then
        s:fake_resize(args.x, args.y, args.width, args.height)
        return { ok = true, result = { screen = s.index, count = screen.count() } }
      end
      s:fake_remove()
      return { ok = true, result = { count = screen.count() } }
    end,
  },
}
