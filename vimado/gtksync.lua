-- vimado/gtksync.lua — writes vimado/gtk.lua's files and flips the live GTK3 theme
-- (#41). At start, and once the ink settles after a change (DEBOUNCE): both
-- slots $XDG_DATA_HOME/themes/vimado-{a,b}/gtk-{3,4}.0/gtk.css get the new CSS (GTK
-- never re-reads the active one, so rewriting it is safe), then Net/ThemeName in
-- $XDG_RUNTIME_DIR/vimado/xsettingsd.conf moves to the other slot and push()
-- tells vimado-xsettingsd.service; open GTK3 and plain GTK 4 windows repaint (#149). gtk-4.0/gtk.css
-- follows too, but libadwaita reads it at start only. settings.ini and
-- gtk-4.0/gtk.css are kept when the user wrote them (no vimado marker line),
-- checked before every write; a user's gtk-3.0/settings.ini also turns the
-- GTK3 part off (empty xsettingsd config: their theme and font win).
-- somewm (#406): no xsettingsd; the same settings go through gsettings
-- (gtk.gsettings), and the served slot is kept in $XDG_RUNTIME_DIR/vimado/gtk-slot.
-- Runtime (awful); everything happens inside start().
local M = {}

local function slurp(path)
  local f = io.open(path)
  if not f then return nil end
  local s = f:read("a")
  f:close()
  return s
end

-- the one step that tells GTK: X11 via xsettingsd, through the user manager
-- (ADR 0010). A nested vimado (VIMADO_SESSION=0) shares the real session's
-- manager, so even with its own XDG dirs (gtk.enabled) it signals nothing:
-- the test HUPs its own xsettingsd.
local function push()
  if os.getenv("VIMADO_SESSION") == "0" then return end
  require("awful").spawn({ "systemctl", "--user", "try-reload-or-restart", "vimado-xsettingsd.service" }, false)
end

-- somewm's step. dconf is as shared as the user manager: a nested vimado writes it
-- only when the test says its bus and gsettings are its own (VIMADO_GSETTINGS=1).
local function gsettings(argvs)
  if os.getenv("VIMADO_SESSION") == "0" and os.getenv("VIMADO_GSETTINGS") ~= "1" then return end
  local spawn = require("awful").spawn
  for _, argv in ipairs(argvs) do spawn(argv, false) end
end

-- seconds the ink must hold before vimado flips: two flips inside one HUP
-- would let xsettingsd read back the slot it already serves and change nothing
M.DEBOUNCE = 0.15

function M.start(theme_id, ink)
  local gears = require("gears")
  local gtk = require("vimado.gtk")
  if not gtk.enabled(os.getenv) then return end  -- nested on the user's real dirs
  local write = require("vimado.kitty").write_atomic
  local home = os.getenv("HOME")
  local data = os.getenv("XDG_DATA_HOME") or (home .. "/.local/share")
  local conf = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
  local run = os.getenv("XDG_RUNTIME_DIR")
  local warned = {}
  local function warn(msg)
    if warned[msg] then return end
    warned[msg] = true
    gears.debug.print_warning("vimado: gtk: " .. msg)
  end

  local function put(path, text)
    gears.filesystem.make_directories(path:match("^(.*)/[^/]+$"))
    local ok, err = write(path, text)
    if not ok then warn(tostring(err)) end
    return ok
  end
  -- a user's file is kept (one warning), re-checked on every write
  local function ours(path, marker)
    if gtk.ours(slurp(path), marker) then return true end
    warn(path .. " is not vimado's (no marker line): kept")
    return false
  end
  local function put_ours(path, marker, text)
    return ours(path, marker) and put(path, text)
  end

  local ini3, ini4 = conf .. "/gtk-3.0/settings.ini", conf .. "/gtk-4.0/settings.ini"
  local css4 = conf .. "/gtk-4.0/gtk.css"
  put_ours(ini3, gtk.MARKER_INI, gtk.settings_ini(theme_id))
  put_ours(ini4, gtk.MARKER_INI, gtk.settings_ini(theme_id, 4))
  local x11 = require("vimado.compat").xsettings()
  local xsconf = x11 and run and (run .. "/vimado/xsettingsd.conf")
  local slotfile = not x11 and run and (run .. "/vimado/gtk-slot")
  if not run then warn("XDG_RUNTIME_DIR unset: GTK3 may not follow the ink live") end
  -- the slot GTK is served: read once (a restart of awesome), then kept here
  local served
  if x11 then
    served = xsconf and gtk.slot_of(slurp(xsconf))
  elseif slotfile then
    served = (slurp(slotfile) or ""):match("^vimado%-[ab]")
  end

  -- point GTK at `slot`; nil: the user's gtk-3.0/settings.ini rules
  local function serve(slot)
    if x11 then
      if xsconf and put(xsconf, gtk.xsettings(slot)) then served = slot; push() end
      return
    end
    gsettings(gtk.gsettings({ dark = gtk.dark(theme_id), slot = slot, served = served,
      user = slot == nil and (slurp(ini3) or "") or nil, cursor = os.getenv("XCURSOR_THEME") }))
    served = slot
    if slotfile then put(slotfile, (slot or "") .. "\n") end
  end

  local written
  local function sync(color)
    if color == written then return end
    if ours(ini3, gtk.MARKER_INI) then
      for _, slot in ipairs(gtk.SLOTS) do
        put(("%s/themes/%s/gtk-3.0/gtk.css"):format(data, slot), gtk.gtk3(theme_id, { accent = color, slot = slot }))
        put(("%s/themes/%s/gtk-4.0/gtk.css"):format(data, slot), gtk.gtk4_theme(theme_id, { accent = color }))
      end
      serve(gtk.flip(served))
    elseif served or not x11 then  -- the user took gtk-3.0 over: stop overriding it
      serve(nil)
    end
    put_ours(css4, gtk.MARKER_CSS, gtk.gtk4(theme_id, { accent = color }))
    written = color
  end

  -- synchronous at start: the unit's ConditionPathExists needs the config
  -- before vimado-session.target starts
  sync(ink.current().color)
  local pending
  local settle = gears.timer({
    timeout = M.DEBOUNCE, single_shot = true,
    callback = function() sync(pending) end,
  })
  ink.subscribe(function(state)  -- debounced: a burst of ink changes writes once
    pending = state.color
    settle:again()
  end)
end

return M
