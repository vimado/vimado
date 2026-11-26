-- vimado/gtksync.lua — writes vimado/gtk.lua's files and flips the live GTK3 theme
-- (#41). At start and on every ink change: both slots
-- $XDG_DATA_HOME/themes/vimado-{a,b}/gtk-3.0/gtk.css get the new CSS (GTK3 never
-- re-reads the active one, so rewriting it is safe), then Net/ThemeName in
-- $XDG_RUNTIME_DIR/vimado/xsettingsd.conf moves to the other slot and push()
-- tells vimado-xsettingsd.service; open GTK3 windows repaint. gtk-4.0/gtk.css
-- follows too, but libadwaita reads it at start only. settings.ini and
-- gtk-4.0/gtk.css are kept when the user wrote them (no vimado marker line).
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
-- manager, so it writes its files but signals nothing. Wayland would swap
-- this for gsettings / the settings portal; the CSS stays the same.
local function push()
  if os.getenv("VIMADO_SESSION") == "0" then return end
  require("awful").spawn({ "systemctl", "--user", "try-reload-or-restart", "vimado-xsettingsd.service" }, false)
end

function M.start(theme_id, ink)
  local gears = require("gears")
  local gtk = require("vimado.gtk")
  local write = require("vimado.kitty").write_atomic
  local home = os.getenv("HOME")
  local data = os.getenv("XDG_DATA_HOME") or (home .. "/.local/share")
  local conf = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
  local run = os.getenv("XDG_RUNTIME_DIR")
  local function warn(msg) gears.debug.print_warning("vimado: gtk: " .. msg) end

  local function put(path, text)
    gears.filesystem.make_directories(path:match("^(.*)/[^/]+$"))
    local ok, err = write(path, text)
    if not ok then warn(tostring(err)) end
    return ok
  end

  -- the user's own files: checked once, kept with one warning
  local function claim(path)
    if gtk.ours(slurp(path)) then return path end
    warn(path .. " is not vimado's (no marker line): kept")
  end
  for _, v in ipairs({ "gtk-3.0", "gtk-4.0" }) do
    local p = claim(("%s/%s/settings.ini"):format(conf, v))
    if p then put(p, gtk.settings_ini(theme_id)) end
  end
  local css4 = claim(conf .. "/gtk-4.0/gtk.css")
  local xsconf = run and (run .. "/vimado/xsettingsd.conf")
  if not run then warn("XDG_RUNTIME_DIR unset: no xsettingsd config, GTK3 won't follow the ink live") end

  local written
  local function sync(state)
    if state.color == written then return end  -- ink.set fires on every tag view
    local css3 = gtk.gtk3(theme_id, { accent = state.color })
    for _, slot in ipairs(gtk.SLOTS) do
      put(("%s/themes/%s/gtk-3.0/gtk.css"):format(data, slot), css3)
    end
    if css4 then put(css4, gtk.gtk4(theme_id, { accent = state.color })) end
    if xsconf and put(xsconf, gtk.xsettings(gtk.next_slot(slurp(xsconf)))) then push() end
    written = state.color
  end
  sync(ink.current())
  ink.subscribe(sync)
end

return M
