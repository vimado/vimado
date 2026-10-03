-- vimado/defaults.lua — built-in knobs. Don't edit: override them from
-- ~/.config/vimado/config.lua or require("vimado").setup{...} (see docs/CUSTOMIZING.md).
-- Pure data: no AwesomeWM requires.
return {
  -- "paper" (ink on newsprint) or "night" (Solarized Dark). Restart awesome to apply.
  theme    = "paper",
  modkey   = "Mod4",          -- Super
  terminal = "kitty",
  editor   = "nvim",
  -- launcher_cmd: unset => rofi with the theme's rasi from this checkout

  -- flavor toggles (mirror mockup TWEAK_DEFAULTS)
  show_registration = false,
  show_margin_notes = false,
  show_toast        = true,
  tag_inks          = true,   -- per-tag accent inks; false => global_ink everywhere
  global_ink        = "red",
  wallpaper_sfx     = "ZAWA ZAWA",
  aux_bar           = true,   -- left side wibar at startup; mod+b toggles

  -- power dialog / launcher fallback commands (logout = awesome.quit)
  power = {
    lock     = "loginctl lock-session",
    reboot   = "systemctl reboot",
    shutdown = "systemctl poweroff",
  },

  -- titlebars on tiled clients? (floating clients always get one)
  titlebars_on_tiled = false,

  -- 9 tags: display name, default layout (mockup name), accent ink
  tags = {
    { name = "dev",  layout = "master", ink = "blue"    },
    { name = "ml",   layout = "master", ink = "red"     },
    { name = "viz",  layout = "bsp",    ink = "magenta" },
    { name = "ops",  layout = "master", ink = "green"   },
    { name = "web",  layout = "cols-2", ink = "cyan"    },
    { name = "chat", layout = "mono",   ink = "yellow"  },
    { name = "mpv",  layout = "mono",   ink = "magenta" },
    { name = "·",    layout = "mono",   ink = "white"   },
    { name = "·",    layout = "mono",   ink = "white"   },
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
    neovim = 1, zathura = 5, ncmpcpp = 2, weechat = 6,
  },
}
