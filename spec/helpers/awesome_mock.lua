-- spec/helpers/awesome_mock.lua
-- Set up minimal AwesomeWM global mocks for unit tests.

-- Fake screen
local fake_screen = {
  { index = 1, geometry = { x=0, y=0, width=1920, height=1080 }, primary = true,
    tags = {
      { name = "1", index = 1, selected = true,  layout = { name = "tile" },     screen = 1 },
      { name = "2", index = 2, selected = false, layout = { name = "floating" }, screen = 1 },
    }
  }
}
fake_screen.count = function() return 1 end
screen = setmetatable(fake_screen, { __index = function(t, k)
  if type(k) == "number" then return rawget(t, k) end
end })

-- Fake client (two clients: Terminal and Firefox)
local fake_clients = {
  { window = 12345, name = "Terminal", class = "xterm", instance = "xterm",
    pid = 1001, minimized = false, maximized = false, floating = false,
    sticky = false, ontop = false, fullscreen = false,
    screen = { index = 1 }, focused = true,
    geometry = function(self) return { x=0, y=0, width=800, height=600 } end,
    tags    = function(self) return {
      { name = "1", index = 1, selected = true, layout = { name = "tile" }, screen = 1 }
    } end,
    raise   = function(self) end,
    kill    = function(self) end,
  },
  { window = 67890, name = "Firefox", class = "firefox", instance = "Navigator",
    pid = 1002, minimized = false, maximized = false, floating = true,
    sticky = false, ontop = false, fullscreen = false,
    screen = { index = 1 }, focused = false,
    geometry = function(self) return { x=100, y=100, width=1200, height=800 } end,
    tags    = function(self) return {
      { name = "2", index = 2, selected = false, layout = { name = "floating" }, screen = 1 }
    } end,
    raise   = function(self) end,
    kill    = function(self) end,
  },
}

client = {
  get   = function() return fake_clients end,
  focus = nil,
}

-- Fake beautiful
beautiful = {
  bg_normal    = "#222222",
  fg_normal    = "#dddddd",
  border_width = 1,
  font         = "sans 10",
  -- Non-serializable values that should be filtered:
  wallpaper    = function() end,  -- function (should be skipped)
}
beautiful.get = function() return beautiful end  -- mimic AwesomeWM's beautiful.get()

-- Fake awful (minimal stubs)
awful = {
  screen = {
    focused = function() return fake_screen[1] end,
  },
  layout = {
    suit = {
      tile     = { name = "tile" },
      floating = { name = "floating" },
      max      = { name = "max" },
    },
    set = function() end,
  },
  tag = {
    add        = function(name, opts) return { name = name } end,
    find_by_name = function(s, name)
      for _, t in ipairs(s.tags) do if t.name == name then return t end end
    end,
    delete     = function(t) end,
    viewonly   = function(t) end,
  },
  spawn = {
    easy_async = function() end,
  },
  key  = function() return {} end,
  prompt = {
    run = function() end,
  },
}

-- Fake gears
gears = {
  table = {
    join = function(...) return {} end,
  },
  filesystem = {
    get_cache_dir      = function() return "/tmp/vimado_ai_test/cache/" end,
    get_xdg_data_home  = function() return "/tmp/vimado_ai_test/" end,
    make_directories   = function() end,
    get_themes_dir     = function() return "/usr/share/awesome/themes/" end,
  },
  debug = {
    print_warning = function(msg) io.stderr:write("[mock warn] " .. msg .. "\n") end,
  },
}

-- Fake naughty
naughty = {
  notify  = function() return {} end,   -- returns a handle (empty table)
  destroy = function(n) end,
}

-- Fake root
root = {
  keys = function() return {} end,
}

-- Fake wibox (minimal stubs)
wibox = {
  widget = {
    textbox   = function() return {
      set_markup = function() end,
      set_text   = function() end,
      get_preferred_size = function() return 0, 0 end,
      wrap       = nil,
    } end,
    separator = function() return {} end,
  },
  layout = {
    fixed = {
      vertical   = function() return {
        add      = function() end,
        reset    = function() end,
        children = {},
      } end,
      horizontal = function() return { add = function() end } end,
    },
  },
  container = {
    constraint = function(w) return w end,
    margin     = function(w) return w end,
  },
}

-- Fake awesome global
do
  local _signals = {}
  awesome = {
    restart = function() end,
    quit    = function() end,
    version = "v4.3",
    connect_signal = function(name, fn)
      if not _signals[name] then _signals[name] = {} end
      table.insert(_signals[name], fn)
    end,
    disconnect_signal = function(name, fn)
      for i, f in ipairs(_signals[name] or {}) do
        if f == fn then table.remove(_signals[name], i); return end
      end
    end,
    emit_signal = function(name, ...)
      if _signals[name] then
        for _, fn in ipairs(_signals[name]) do fn(...) end
      end
    end,
    _reset_signals = function()
      _signals = {}
    end,
  }
end

-- Make awful.spawn callable while preserving easy_async
awful.spawn = setmetatable(
  { easy_async = function() end },
  { __call = function(_, ...) end }
)

-- Register AwesomeWM globals in package.preload so that
-- require("gears"), require("awful"), etc. resolve correctly
-- in modules that use top-level require() calls.
package.preload["gears"]     = function() return gears end
package.preload["awful"]     = function() return awful end
package.preload["naughty"]   = function() return naughty end
package.preload["wibox"]     = function() return wibox end
package.preload["beautiful"] = function() return beautiful end
