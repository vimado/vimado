-- vimado/qtsync.lua — writes vimado/qt.lua's files for qt6ct (#137), with `qt = true`.
-- At start, and once the ink settles after a change (DEBOUNCE):
-- $XDG_CONFIG_HOME/qt6ct/colors/vimado.conf first, then qt6ct/qt6ct.conf, each
-- atomically. qt6ct watches its config dir, not the scheme: rewriting only the
-- scheme repaints nothing, and open Qt windows follow ~3 s later (qt6ct's own
-- debounce). Both files are kept when the user wrote them (no vimado marker
-- line), checked before every write. QT_QPA_PLATFORMTHEME=qt6ct must reach the
-- session env (environment.d/90-vimado.conf, docs/CUSTOMIZING.md#qt).
-- Runtime (awful); everything happens inside start().
local M = {}

local function slurp(path)
  local f = io.open(path)
  if not f then return nil end
  local s = f:read("a")
  f:close()
  return s
end

-- seconds the ink must hold before vimado writes (a run of tag switches writes once)
M.DEBOUNCE = 0.15

function M.start(theme_id, ink)
  local gears = require("gears")
  local qt = require("vimado.qt")
  if not qt.enabled(os.getenv) then return end  -- nested on the user's real dirs
  local write = require("vimado.kitty").write_atomic
  local home = os.getenv("HOME")
  local dir = (os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")) .. "/qt6ct"
  local scheme_path, conf_path = dir .. "/colors/vimado.conf", dir .. "/qt6ct.conf"
  local warned = {}
  local function warn(msg)
    if warned[msg] then return end
    warned[msg] = true
    gears.debug.print_warning("vimado: qt: " .. msg)
  end

  -- a user's file is kept (one warning), re-checked on every write
  local function put_ours(path, text)
    if not qt.ours(slurp(path)) then
      warn(path .. " is not vimado's (no marker line): kept")
      return false
    end
    gears.filesystem.make_directories(path:match("^(.*)/[^/]+$"))
    local ok, err = write(path, text)
    if not ok then warn(tostring(err)) end
    return ok
  end

  -- the user's GTK icon theme (vimado writes none): re-read per write, a user edit is cheap to follow
  local gtk_ini = (os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")) .. "/gtk-3.0/settings.ini"
  local written
  local function sync(color)
    if color == written then return end
    -- scheme first: the conf write is what qt6ct reloads on
    if put_ours(scheme_path, qt.scheme(theme_id, { accent = color })) then
      put_ours(conf_path, qt.conf(scheme_path, { icon_theme = qt.icon_theme(slurp(gtk_ini)) }))
    end
    written = color
  end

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
