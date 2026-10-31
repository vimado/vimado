-- ~/.config/vimado/config.lua — your vimado overrides (survives updates).
-- Return only the keys you change; the rest come from vimado/defaults.lua.
-- Maps merge (app_tags, wallpaper_sfx_jp, wallpaper_images; false drops a key),
-- lists replace (tags). Unknown keys or bad values skip this file with a
-- notification. Restart awesome (mod+ctrl+r) to apply. See docs/CUSTOMIZING.md.
return {
  -- theme    = "manga-yoru", -- or manga-yami/-kuro/-shiro/-sakura; default manga-kami
  -- density  = "normal",  -- "normal" | "touch" | "tv": resizes the chrome (restart to apply)
  -- keyhint  = false,     -- true shows a bottom-centre strip of key hints while no client has focus
  -- terminal = "alacritty",
  -- editor   = "hx",
  -- modkey   = "Mod1",
  -- show_toast = false,
  -- power    = { lock = "slock" },
  -- app_tags = { gimp = 3, weechat = false },
  -- wallpaper_mode = "panel",                         -- "pattern" | "panel" | "full"
  -- wallpaper_images = { full = "~/Pictures/city.png" },
  -- ai = { ollama = { model = "qwen2.5:3b" } },        -- vimado AI chat on mod+g (needs Ollama)
  -- mcp = true,                                       -- agent control over bin/vimado-mcp (docs/mcp.md)
}
