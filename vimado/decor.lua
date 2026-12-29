-- vimado/decor.lua — manga print-page decorations (registration marks, page
-- mark, margin notes, empty-tag speech bubble). All toggled via vimado.config.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local aux = require("vimado.aux")
local gutter = require("vimado.gutter")
local states = require("vimado.states")
local compat = require("vimado.compat")
local draw = require("vimado.draw")

local D = {}

local function overlay(s, geo)
  local w = wibox{ screen = s, x = geo.x, y = geo.y, width = geo.width, height = geo.height,
    bg = "#00000000", visible = true, ontop = false, type = "desktop" }
  w.input_passthrough = true
  return w
end

local function reg_mark(s, corner)
  local size = palette.dpx(28)
  local dp = palette.dpx
  local g = s.geometry
  -- clear of the gutter on its side (#706); no bottom bar anymore (styles.css .awm-reg)
  local gw = gutter.width(s)
  local on_right = config.gutter_side == "right"
  local left = g.x + (on_right and 0 or gw) + dp(14)
  local right = g.x + g.width - (on_right and gw or 0) - dp(42)
  local pos = {
    tl = { x = left,  y = g.y + dp(34) },
    tr = { x = right, y = g.y + dp(34) },
    bl = { x = left,  y = g.y + g.height - dp(48) },
    br = { x = right, y = g.y + g.height - dp(48) },
  }
  local p = pos[corner]
  local w = wibox{ screen = s, x = p.x, y = p.y, width = size, height = size,
    bg = "#00000000", visible = true, type = "desktop" }
  w.input_passthrough = true
  w:setup{
    {
      markup = "<span foreground='"..palette.ansi.red.."'>+</span>",
      font = "Iosevka Charon Bold 24", [compat.ALIGN] = "center", valign = "center",
      widget = wibox.widget.textbox },
    widget = wibox.container.background }
  return w
end

-- Builds every decoration for the screen's current geometry. Returns the
-- wiboxes plus the undo functions for hooks that outlive them (global client
-- signals, ink subscriptions), so dispose() can tear a build down cleanly.
local function build(s)
  local d = { wiboxes = {}, undo = {} }

  -- print-page marks are manga's (components/Decorations)
  local manga = palette.skin == "manga"
  if manga and config.show_registration then
    for _, c in ipairs({ "tl", "tr", "bl", "br" }) do
      d.wiboxes[#d.wiboxes + 1] = reg_mark(s, c)
    end
  end

  -- page mark / margin note, top-right margin
  if manga and config.show_margin_notes then
    local g = s.geometry
    -- the mockup puts both this and the top-right reg mark in the corner
    -- (.awm-pagemark / .awm-reg.tr); with marks on, sit 8px left of the mark
    local dp = palette.dpx
    local right = (config.show_registration and dp(42 + 8) or dp(10))
      + (config.gutter_side == "right" and gutter.width(s) or 0) -- clear of a right gutter (#706)
    local w = wibox{ screen = s, x = g.x + g.width - dp(140) - right, y = g.y + dp(40),
      width = dp(140), height = dp(44), bg = "#00000000", visible = true, type = "desktop" }
    w.input_passthrough = true
    w:setup{
      draw.runs{
        markup = "<span font='"..palette.fonts.hand.."' foreground='"..palette.role.fg_3.."'>chapter 14</span>\n"..
                 "<span font='"..palette.fonts.mono_sm.."' foreground='"..palette.role.fg_4.."'>p. 047 → 048</span>",
        align = "right", screen = s },
      widget = wibox.container.background }
    d.wiboxes[#d.wiboxes + 1] = w
  end

  -- empty-tag speech bubble
  local bubble = wibox{ screen = s, width = 320, height = 96,
    x = s.geometry.x + math.floor(s.geometry.width / 2) - 160,
    y = s.geometry.y + math.floor(s.geometry.height / 2) - 48,
    bg = palette.role.bg, border_width = palette.dpx(palette.skin == "manga" and 2 or 1),
    border_color = palette.skin == "manga" and palette.role.border_default or palette.role.border_subtle,
    visible = false, ontop = false, type = "desktop" }
  bubble.input_passthrough = true
  -- two textboxes, not one with "\n": pango drops the small second line
  -- when it shares a layout with the tall Yusei line
  -- manga's SHIIN mixes two fonts (#397); nahui's one line is a textbox
  local title = manga and draw.runs{ align = "center", screen = s }
    or wibox.widget{ [compat.ALIGN] = "center", widget = wibox.widget.textbox }
  -- nahui's .art slot: a 64px line glyph over the message (EmptyState/README.md)
  local art_h = palette.px(64)
  local art = not manga and wibox.widget{
    require("vimado.lineicon").new("empty", palette.role.fg_3, art_h),
    forced_height = art_h + palette.dpx(6), valign = "top", widget = wibox.container.place } or nil
  local hint = wibox.widget{ [compat.ALIGN] = "center", widget = wibox.widget.textbox,
    markup = manga
      and "<span font='"..palette.fonts.mono_sm.."' foreground='"..palette.role.fg_3.."'>nothing running here · mod+r to launch</span>"
      or "<span font='"..palette.fonts.shell_sm.."' foreground='"..palette.role.accent.."'>Mod</span>"..
         "<span font='"..palette.fonts.shell_sm.."' foreground='"..palette.role.fg_3.."'>+r launcher</span>" }
  -- components/EmptyState: manga SHIIN in the tag ink; nahui one factual line
  local function paint_bubble(state)
    if manga then
      title.markup = "<span font='"..palette.fonts.title.."'>SHIIN.</span>  "..
        "<span font='"..palette.fonts.jp.."' foreground='"..state.color.."'>シーン</span>"
    else
      -- .msg: UI face, 600 13px (9.75pt), fg-1
      title.markup = "<span font='"..palette.fonts.ui_md.."' font_weight='600' foreground='"..palette.role.fg_1.."'>"..
        gears.string.xml_escape(require("vimado.skin").text("nahui", "empty")).."</span>"
    end
  end
  paint_bubble(ink.current())
  ink.subscribe(paint_bubble)
  d.undo[#d.undo + 1] = function() ink.unsubscribe(paint_bubble) end
  bubble:setup{ { art, title, hint, layout = wibox.layout.fixed.vertical },
    margins = palette.dpx(14), widget = wibox.container.margin }
  -- size to the rendered text: font metrics, DPI and density change both extents
  local tw1, th1 = compat.preferred_size(title, s)
  local tw2, th2 = compat.preferred_size(hint, s)
  local th0 = art and art.forced_height or 0
  -- the margins as the container takes them: dpx(28) can round 1px under 2 * dpx(14)
  local pad = 2 * palette.dpx(14)
  bubble.width = math.max(math.ceil(math.max(tw1, tw2)), art and art_h or 0) + pad
  bubble.x = s.geometry.x + math.floor((s.geometry.width - bubble.width) / 2)
  bubble.height = th0 + th1 + th2 + pad
  bubble.y = s.geometry.y + math.floor((s.geometry.height - bubble.height) / 2)
  local function refresh_bubble()
    local t = aux.primary_tag(s)
    bubble.visible = (t ~= nil) and not states.tag_occupied(t)
  end
  s:connect_signal("tag::history::update", refresh_bubble)
  client.connect_signal("tagged", refresh_bubble)
  client.connect_signal("untagged", refresh_bubble)
  client.connect_signal(compat.signal("unmanage"), refresh_bubble)
  -- a cut (#191) hides a client without untagging it
  client.connect_signal("property::hidden", refresh_bubble)
  d.undo[#d.undo + 1] = function()
    s:disconnect_signal("tag::history::update", refresh_bubble)
    client.disconnect_signal("tagged", refresh_bubble)
    client.disconnect_signal("untagged", refresh_bubble)
    client.disconnect_signal(compat.signal("unmanage"), refresh_bubble)
    client.disconnect_signal("property::hidden", refresh_bubble)
  end
  refresh_bubble()
  d.wiboxes[#d.wiboxes + 1] = bubble
  return d
end

local function dispose(s)
  local d = s._decor
  if not d then return end
  for _, f in ipairs(d.undo) do f() end
  for _, w in ipairs(d.wiboxes) do w.visible = false end
  s._decor = nil
end

function D.setup(s)
  s._decor = build(s)
  -- everything is placed from s.geometry: rebuild on resolution changes /
  -- rotation, and tear down when RandR replaces the screen object outright
  -- (a fresh setup() runs for the new one)
  s:connect_signal("property::geometry", function()
    dispose(s)
    s._decor = build(s)
  end)
  s:connect_signal("removed", function() dispose(s) end)
  -- the gutter widened or narrowed (#721): the marks clear it again
  awesome.connect_signal("vimado::gutter_width", function(sc)
    if sc ~= s or not s.valid then return end
    dispose(s)
    s._decor = build(s)
  end)
end

return D
