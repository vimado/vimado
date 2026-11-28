-- vimado/defaults.lua — built-in knobs. Don't edit: override them from
-- ~/.config/vimado/config.lua or require("vimado").setup{...} (see docs/CUSTOMIZING.md).
-- Pure data: no AwesomeWM requires.
return {
  -- manga-kami (newsprint), manga-yoru (indigo night), manga-yami (sumi night),
  -- manga-kuro (true black), manga-shiro (true white) or manga-sakura (blossom);
  -- nahui-midnight, nahui-paper, nahui-forest or nahui-forest-light pick the nahui skin (in progress, #32).
  -- Restart awesome to apply.
  theme    = "manga-kami",
  -- normal, touch or tv: bar height, hit targets, chrome font, gaps, borders
  -- (vimado/density.lua). Restart awesome to apply.
  density  = "normal",
  modkey   = "Mod4",          -- Super
  terminal = "kitty",
  -- theme kitty from the active theme + tag ink: writes ~/.config/kitty/vimado.conf
  -- and reloads your kittys (SIGUSR1); needs `include vimado.conf` in kitty.conf
  kitty    = true,
  -- theme GTK 3/4 apps from the theme + tag ink (vimado/gtk.lua): writes the
  -- vimado-a/vimado-b themes, gtk-{3,4}.0/settings.ini and gtk-4.0/gtk.css (a file
  -- you wrote yourself is kept); live in GTK3 with vimado-xsettingsd.service
  gtk      = true,
  -- theme Qt6 apps via qt6ct (vimado/qt.lua), opt-in: needs qt6ct and
  -- QT_QPA_PLATFORMTHEME=qt6ct in the session env (docs/CUSTOMIZING.md#qt);
  -- writes ~/.config/qt6ct/{qt6ct.conf,colors/vimado.conf} (a file you wrote is kept)
  qt       = false,
  editor   = "nvim",
  -- "Files" in the desk menu and the palette; any command (a GTK/Qt file manager).
  -- Never pcmanfm-qt --desktop: it paints over the wallpaper and desk menu.
  file_manager = "thunar",
  -- launcher_cmd: unset => rofi with the theme's rasi from this checkout
  -- screenshot_cmd: unset => Print saves a region, shift+Print the focused window,
  -- mod+Print the screen (vimado.screenshot); set => it replaces Print's action only

  -- flavor toggles (mirror mockup TWEAK_DEFAULTS)
  show_registration = false,
  show_margin_notes = false,
  show_toast        = true,
  -- warn (log + toast) when another daemon owns the notification D-Bus name;
  -- false for a deliberate dunst/mako setup. The check still runs (#78)
  warn_notify_owner = true,
  tag_inks          = true,   -- per-tag accent inks; false => global_ink everywhere
  global_ink        = "red",
  wallpaper_sfx     = "ZAWA ZAWA",
  -- "pattern" (Cairo halftone), "panel" (image in one koma on the desk) or
  -- "full" (image full bleed). A tag can override it: tags[i].wallpaper.
  wallpaper_mode    = "pattern",
  wallpaper_ink_print = true, -- grayscale + contrast on the image modes
  -- image per mode; relative paths resolve against this checkout, "~/" to $HOME
  wallpaper_images = {
    panel = "wallpapers/cat-warrior.svg",
    full  = "wallpapers/city.svg",
  },
  aux_bar           = true,   -- left side wibar at startup; mod+b toggles
  keyhint           = false,  -- bottom-centre key hint strip while no client has focus, or a modal mode holds
  -- vimado AI (Ollama chat, mod+g): false, true (its defaults) or its options
  -- table, e.g. { ollama = { model = "qwen2.5:3b" } }; see docs/ai.md
  ai                = false,
  -- MCP control of this session by an agent (Claude): false, true (tiers read
  -- + act) or { allow = { "read", "act", "screen", "spawn" } } (tiers in vimado/mcp/policy.lua)
  mcp               = false,
  -- vim-like modal layer (vimado/modes.lua, #154, ADR 0014): true (mod+; enters
  -- normal mode; mod+shift+m / mod+shift+p media / pointer mode), false (the
  -- global keys only) or { key = "Mod4+semicolon" } (modifiers + keysym, X names)
  modal             = true,
  -- keys: unset. A global key by its id (the description mod+s shows) ->
  -- a combo ("mod" is modkey) or false to unbind it; the mode key stays:
  -- keys = { ["show keybinds"] = "mod+F1", ["toggle mark"] = false }

  -- power dialog / launcher fallback commands (logout = awesome.quit)
  power = {
    lock     = "loginctl lock-session",
    suspend  = "systemctl suspend",
    reboot   = "systemctl reboot",
    shutdown = "systemctl poweroff",
    -- seconds idle before the X screensaver fires, which xss-lock locks on
    -- (600 is the X server's own default); 0 = never
    idle     = 600,
    -- seconds idle before DPMS turns the screen off (xset dpms; skipped on a
    -- server without DPMS); 0 = DPMS off
    blank    = 900,
    -- seconds after the idle lock (logind's IdleSinceHint, fed by
    -- vimado-xss-lock.service) before `suspend` runs; 0 = never
    suspend_after = 0,
    -- at the critical battery crossing, after a one-poll grace:
    -- "suspend" | "hibernate" | "poweroff" | false
    critical_action = "suspend",
  },

  -- percent left, while discharging, at which the battery cell alerts and
  -- a toast shows (laptops only: no battery, no cell)
  battery = { low = 15, critical = 5 },

  -- manga bar: hide the tasklist while the viewed tags hold fewer clients than
  -- tasklist_min (one entry repeats the titlebar); 0 = always show it
  wibar = { tasklist_min = 2 },

  -- titlebars on tiled clients? (floating clients always get one; the
  -- mockup draws one on every window)
  titlebars_on_tiled = true,

  -- 9 tags: display name, layout (awesome name; unset: tile, tilebottom on
  -- portrait screens), accent ink, and an optional wallpaper override:
  -- wallpaper = { mode = "panel", image = "~/x.png" }
  tags = {
    { name = "dev",  ink = "blue"    },
    { name = "ml",   ink = "red"     },
    { name = "viz",  layout = "fairh", ink = "magenta" },
    { name = "ops",  ink = "green"   },
    { name = "web",  layout = "fair",  ink = "cyan"    },
    { name = "chat", layout = "max",   ink = "yellow"  },
    { name = "mpv",  layout = "max",   ink = "magenta" },
    { name = "docs", ink = "yellow"  },
    { name = "·",    layout = "max",   ink = "white"   },
  },

  -- big SFX word -> JP kana (wallpaper)
  wallpaper_sfx_jp = {
    ["ZAWA ZAWA"] = "ザワザワ",
    ["KATA KATA"] = "カタカタ",
    ["KIRA KIRA"] = "キラキラ",
    ["DOON"]      = "ドーン",
    ["SHIIN"]     = "シーン",
  },

  -- per-app target tag for launcher routing (mockup onLaunch map)
  app_tags = {
    jupyter = 2, kitty = 1, mpv = 7, firefox = 5, btop = 4,
    neovim = 1, zathura = 5, ncmpcpp = 2, weechat = 6, less = 8,
  },
}
