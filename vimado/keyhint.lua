-- vimado/keyhint.lua — bottom-centre key hint strip (components/Keyhint): five
-- `Mod + key  action` spans on an ink bar, shown only while no client on the
-- screen has focus. Off unless config.keyhint. The labels are read from the
-- real keymap (awful.key.hotkeys), so a rebinding shows up here.
-- While a modal mode holds (vimado::modal, vimado/modes.lua) the strip shows that
-- mode's labelled keys, or the open sub-state's (vimado/modehint.lua), whether
-- or not a client has focus, on the focused screen only (#162). Keys that
-- don't fit the work area are dropped from the end; the palette lists all.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local config = require("vimado.config")
local ui = require("vimado.ui")
local modehint = require("vimado.modehint")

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

local function span(col, text) return "<span foreground='" .. col .. "'>" .. ui.esc(text) .. "</span>" end

-- the first n items of a modehint strip; n < #items ends in an ellipsis
local function mode_markup(strip, n, accent)
  local out = {}
  if strip.head then
    out[1] = span(accent, strip.head.key) .. "  " .. span(palette.ink_4, strip.head.label or "")
  end
  for i = 1, math.min(n, #strip.items) do
    local it = strip.items[i]
    out[#out + 1] = span(palette.paper, it.key) .. "  " .. span(palette.ink_4, it.label)
  end
  if n < #strip.items then out[#out + 1] = span(palette.ink_4, "…") end
  return table.concat(out, span(palette.ink_4, "   ·   "))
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
  local mode  -- the running mode's info while one holds (vimado::modal), else nil
  local function in_mode() return mode ~= nil and s == awful.screen.focused() end

  local function paint()
    if not in_mode() then tb.markup = markup(ink.current().color); return end
    local strip = modehint.strip(mode)
    if not strip then tb.markup = ""; return end
    local accent = ink.current().color
    local room = s.workarea.width - 2 * palette.metrics.gap_outer - palette.px(28)
    local n = #strip.items
    tb.markup = mode_markup(strip, n, accent)
    while n > 0 and tb:get_preferred_size(s) > room do
      n = n - 1
      tb.markup = mode_markup(strip, n, accent)
    end
  end

  -- client.focus is nil for a moment mid tag switch: look once the dust settles
  local function refresh()
    gears.timer.delayed_call(function()
      if not s.valid then return end
      local show = in_mode() or empty(s)
      if show then paint(); place() end
      bar.visible = show
    end)
  end

  local function on_modal(event, info)
    mode = event ~= "exit" and info or nil
    refresh()
  end

  local function on_ink() if bar.visible then paint(); place() end end
  awesome.connect_signal("vimado::modal", on_modal)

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
    awesome.disconnect_signal("vimado::modal", on_modal)
    bar.visible = false
  end)

  refresh()
  return bar
end

return K
