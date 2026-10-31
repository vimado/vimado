-- vimado/keyhint.lua — bottom-centre key hint strip (components/Keyhint): five
-- `Mod + key  action` spans on an ink bar, shown only while no client on the
-- screen has focus. Off unless config.keyhint. The labels are read from the
-- real keymap (awful.key.hotkeys), so a rebinding shows up here.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local config = require("vimado.config")
local ui = require("vimado.ui")

local K = {}

-- keymap description -> label shown next to the key
local HINTS = {
  { "terminal",           "terminal" },
  { "launcher",           "launcher" },
  { "command palette",    "palette" },
  { "toggle aux side bar", "side bar" },
  { "show keybinds",      "keys" },
}

local function lookup(description)
  for _, hk in ipairs(awful.key.hotkeys) do
    if hk.description == description then return hk end
  end
end

-- "Mod4" is the config's modkey, shown as Mod; other modifiers keep their name
local function key_label(hk)
  local parts = {}
  for _, m in ipairs(hk.mod) do parts[#parts + 1] = m == config.modkey and "Mod" or m end
  parts[#parts + 1] = hk.key
  return parts
end

local function markup(accent)
  local out = {}
  for _, h in ipairs(HINTS) do
    local hk = lookup(h[1])
    if hk then
      local keys = {}
      for i, p in ipairs(key_label(hk)) do
        local col = (p == "Mod") and accent or palette.paper
        keys[i] = "<span foreground='" .. col .. "'>" .. ui.esc(p) .. "</span>"
      end
      out[#out + 1] = table.concat(keys, "<span foreground='" .. palette.ink_4 .. "'>+</span>")
        .. "  <span foreground='" .. palette.ink_4 .. "'>" .. ui.esc(h[2]) .. "</span>"
    end
  end
  return table.concat(out, "<span foreground='" .. palette.ink_4 .. "'>   ·   </span>")
end

-- no client of s holds focus (client.focus may sit on another screen)
local function empty(s)
  local c = client.focus
  return not (c and c.screen == s)
end

function K.setup(s)
  local tb = wibox.widget{ font = palette.fonts.mono_sm, align = "center", widget = wibox.widget.textbox }
  local bar = wibox{
    screen = s, visible = false, ontop = true, type = "dock",
    bg = palette.ink, fg = palette.paper, height = palette.metrics.wibar_height,
    widget = wibox.widget{ tb, left = palette.px(14), right = palette.px(14), widget = wibox.container.margin },
  }

  local function place()
    local wa = s.workarea  -- already clear of the aux bar (left column / bottom row)
    local w = tb:get_preferred_size(s) + palette.px(28)
    bar.width = w
    bar.x = wa.x + math.floor((wa.width - w) / 2)
    bar.y = wa.y + wa.height - bar.height - palette.metrics.gap_outer
  end
  local function paint() tb.markup = markup(ink.current().color) end

  -- client.focus is nil for a moment mid tag switch: look once the dust settles
  local function refresh()
    gears.timer.delayed_call(function()
      if not s.valid then return end
      if empty(s) then paint(); place() end
      bar.visible = empty(s)
    end)
  end

  local function on_ink() if bar.visible then paint(); place() end end

  client.connect_signal("focus", refresh)
  client.connect_signal("unfocus", refresh)
  client.connect_signal("unmanage", refresh)
  s:connect_signal("tag::history::update", refresh)
  s:connect_signal("property::workarea", on_ink)
  ink.subscribe(on_ink)
  -- RandR can replace the screen object: a fresh setup() runs for the new one
  s:connect_signal("removed", function()
    client.disconnect_signal("focus", refresh)
    client.disconnect_signal("unfocus", refresh)
    client.disconnect_signal("unmanage", refresh)
    ink.unsubscribe(on_ink)
    bar.visible = false
  end)

  refresh()
  return bar
end

return K
