-- bin/gen-gtk.lua — vimado/tokens.lua -> gtk/vimado-<theme>.{gtk3,gtk4-theme,gtk4}.css per theme
-- (the theme's accent; the WM renders the live ink into the slots itself).
-- Usage: lua5.3 bin/gen-gtk.lua <outdir> (make gen-gtk), from the checkout root.
local gtk = require("vimado.gtk")
local kitty = require("vimado.kitty")

local dir = arg[1] or error("usage: lua5.3 bin/gen-gtk.lua <outdir>")
for _, id in ipairs(gtk.themes()) do
  for _, v in ipairs({ { "gtk3", "gtk3" }, { "gtk4-theme", "gtk4_theme" }, { "gtk4", "gtk4" } }) do
    local ok, err = kitty.write_atomic(("%s/vimado-%s.%s.css"):format(dir, id, v[1]), gtk[v[2]](id))
    if not ok then
      io.stderr:write("gen-gtk: ", err, "\n")
      os.exit(1)
    end
  end
end
