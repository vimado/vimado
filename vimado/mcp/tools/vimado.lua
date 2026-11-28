-- vimado/mcp/tools/vimado.lua — MCP tools for vimado's own state: theme, skin,
-- density, inks, per-tag layout and wallpaper, and config checks that go
-- through vimado.settings (defaults < config.lua < setup{}) like the startup does.
local schema = require("vimado.mcp.schema")
local config = require("vimado.config")
local settings = require("vimado.settings")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local notifyargs = require("vimado.mcp.notifyargs")

-- what vimado_ui can do to each piece of chrome; runtime modules load lazily
local UI = {
  launcher   = { open = function() require("vimado.launcher").open() end },
  cmdpalette = { open = function() require("vimado.cmdpalette").open() end,
                 hide = function() require("vimado.cmdpalette").hide() end },
  deskmenu   = { open = function() require("vimado.deskmenu").show() end,
                 hide = function() require("vimado.deskmenu").hide() end },
  -- open only shows the dialog: every choice in it still needs a click
  power      = { open = function() require("vimado.power").open() end,
                 hide = function() require("vimado.power").hide() end },
  aux_bar    = { toggle = function() require("vimado.wibar").toggle_aux() end },
  -- the Mod+Space popup without its keygrabber: stays up until hide
  layoutswitcher = { open = function() require("vimado.layoutswitcher").open() end,
                     hide = function() require("vimado.layoutswitcher").hide() end },
  -- the level as given, not read from a mixer: a nested session would change
  -- the host's volume. Stays up until hide.
  osd        = { open = function(a) require("vimado.osd").show(a.kind or "volume", a.level or 50, a.muted, true) end,
                 hide = function() require("vimado.osd").hide() end },
}
-- arguments only osd takes
local OSD_ARGS = { "kind", "level", "muted" }

-- chrome vimado_ui holds up (no keygrabber or timer closes it): module names
local HELD = { layoutswitcher = "vimado.layoutswitcher", osd = "vimado.osd" }

-- what is held up now; a module never loaded holds nothing
local function held()
  local out = {}
  for what, mod in pairs(HELD) do
    local m = package.loaded[mod]
    out[what] = m ~= nil and m.visible() or false
  end
  return out
end

-- held chrome must not outlive the agents: hide it when the last one leaves
local release_hooked = false
local function hook_release()
  if release_hooked then return end
  release_hooked = true
  awesome.connect_signal("vimado::mcp_agents", function(n)
    if n > 0 then return end
    for _, mod in pairs(HELD) do
      local m = package.loaded[mod]
      if m and m.visible() then m.hide() end
    end
  end)
end
local UI_WHAT, UI_ACTIONS = {}, { "open", "hide", "toggle" }
for k in pairs(UI) do UI_WHAT[#UI_WHAT + 1] = k end
table.sort(UI_WHAT)

-- the live layout of tag i on the primary screen, if it exists
local function live_layout(i)
  local s = screen.primary
  local t = s and s.tags[i]
  return t and t.layout and t.layout.name
end

return {
  {
    name = "vimado_state",
    description = "vimado's live state: theme, skin, density, current accent ink, per-tag "
      .. "inks, layouts and wallpapers, keyhint, vimado AI on, which MCP tiers/tools this "
      .. "agent is allowed, the bar's agent cell state, held: the vimado_ui chrome held up "
      .. "(layoutswitcher, osd), and overlay: the keys a vimado_restart overlay set (nested "
      .. "sessions), and modal: the running mode of the modal layer (mode, pending keys, "
      .. "count, the keys it offers), absent when none runs.",
    inputSchema = schema.object({}),
    handler = function()
      local tags = {}
      for i, tdef in ipairs(config.tags) do
        local wall = settings.wallpaper(config, i, os.getenv("HOME"))
        tags[i] = { index = i, name = tdef.name, ink = tdef.ink,
          layout = live_layout(i) or settings.tag_layout(tdef, false),
          wallpaper = { mode = wall.mode, image = wall.image, custom = wall.custom } }
      end
      return { ok = true, result = {
        theme = config.theme, skin = palette.skin, density = config.density,
        ink = ink.current().name, tag_inks = config.tag_inks, global_ink = config.global_ink,
        keyhint = config.keyhint, ai = config.ai ~= false,
        overlay = config.overlaid,  -- keys vimado_restart layered over config.lua
        mcp_allow = type(config.mcp) == "table" and config.mcp.allow or nil, tags = tags,
        agent = require("vimado.mcp.ack").state(),  -- the wibar agent cell
        held = held(),  -- vimado_ui chrome held up: layoutswitcher, osd
        modal = require("vimado.mcp.modalstate").project(require("vimado.modes").info(),
          require("vimado.modal").help, require("vimado.bindings").installed),
      } }
    end,
  },
  {
    name = "vimado_config_validate",
    description = "Check a partial vimado config (same keys as ~/.config/vimado/config.lua) "
      .. "against the live one without applying it. Returns valid, or the first error.",
    inputSchema = schema.object({ overlay = { type = "object" } }, { "overlay" }),
    handler = function(args)
      local err = settings.validate(args.overlay, settings.merge(config, args.overlay))
      if err then return { ok = true, result = { valid = false, error = err } } end
      return { ok = true, result = { valid = true } }
    end,
  },
  {
    name = "vimado_config_apply",
    description = "Apply a partial vimado config to the running session, through the same "
      .. "validation as ~/.config/vimado/config.lua. Only keys that can change live: "
      .. "global_ink, tag_inks, tags (the whole list, as in vimado_state: same count and "
      .. "names; ink, layout, wallpaper may change), wallpaper_mode, wallpaper_images, "
      .. "wallpaper_sfx, titlebars_on_tiled. In memory only: a restart reverts it.",
    inputSchema = schema.object({ overlay = { type = "object" } }, { "overlay" }),
    handler = function(args)
      local merged, keys = settings.overlay(config, args.overlay)
      if not merged then return { ok = false, error = keys } end
      local old = {}
      for i, t in ipairs(config.tags) do old[i] = t.layout end
      settings.replace(config, merged)
      awesome.emit_signal("vimado::config_changed", keys)
      -- a tag layout the overlay changed applies to tag i on every screen
      local awful, layouts = require("awful"), require("vimado.layouts")
      for i, tdef in ipairs(config.tags) do
        if tdef.layout and tdef.layout ~= old[i] then
          for si = 1, screen.count() do
            local t = screen[si].tags[i]
            if t then awful.layout.set(layouts.by_name[tdef.layout], t) end
          end
        end
      end
      return { ok = true, result = { applied = keys } }
    end,
  },
  {
    name = "vimado_ui",
    description = "Open or hide vimado chrome: launcher (open), cmdpalette, deskmenu, power "
      .. "(the dialog only: choices still need a click), aux_bar (toggle), layoutswitcher "
      .. "(the Mod+Space popup; set_layout moves its selection), osd (the volume/brightness "
      .. "card at kind, level, muted as given; no mixer is touched). layoutswitcher and osd "
      .. "stay up until hide, or until the last agent disconnects (vimado_state.held says "
      .. "what is up). The key hint shows itself on an empty desk with keyhint on.",
    inputSchema = schema.object({ what = { type = "string", enum = UI_WHAT },
      action = { type = "string", enum = UI_ACTIONS },
      kind = { type = "string", enum = { "volume", "brightness" }, description = "osd only" },
      level = { type = "integer", minimum = 0, maximum = 100, description = "osd only (default 50)" },
      muted = { type = "boolean", description = "osd only" },
    }, { "what", "action" }),
    handler = function(args)
      if args.what ~= "osd" then
        for _, k in ipairs(OSD_ARGS) do
          if args[k] ~= nil then return { ok = false, error = k .. " is only for osd" } end
        end
      elseif args.muted ~= nil and (args.kind or "volume") ~= "volume" then
        return { ok = false, error = "muted is only for kind volume" }
      end
      local f = UI[args.what][args.action]
      if not f then
        local can = {}
        for a in pairs(UI[args.what]) do can[#can + 1] = a end
        table.sort(can)
        return { ok = false, error = ("%s can: %s"):format(args.what, table.concat(can, ", ")) }
      end
      if HELD[args.what] and args.action == "open" then hook_release() end
      f(args)
      return { ok = true, result = { what = args.what, action = args.action } }
    end,
  },
  {
    name = "vimado_notify",
    description = "Show a vimado notification, labelled as coming from the agent (so a "
      .. "critical one keeps the agent's edge, not the accent). Plain text (markup is "
      .. "escaped). preset: low, normal (default), critical (closes after "
      .. notifyargs.CRITICAL_TIMEOUT .. " s, unlike an app's). actions: up to 3 button labels; "
      .. "a click logs 'vimado_notify: action N clicked' to vimado_log, N being its position in "
      .. "your list (awesome 4.3 lays the buttons out in hash order, not that order). icon: an "
      .. "icon name looked up in /usr/share/pixmaps and hicolor, never "
      .. "a path; icon_found says whether it was. Prefer this over notify-send.",
    inputSchema = schema.object({
      title = { type = "string" }, text = { type = "string" },
      preset = { type = "string", enum = notifyargs.PRESETS },
      actions = { type = "array", maxItems = notifyargs.MAX_ACTIONS,
        items = { type = "string", minLength = 1 } },
      icon = { type = "string" },
    }, { "text" }),
    handler = function(args)
      local n, err = notifyargs.build(args)
      if not n then return { ok = false, error = err } end
      local naughty = require("naughty")
      local icon = n.icon and require("awful.util").geticonpath(n.icon, { "png", "svg" },
        notifyargs.ICON_DIRS, 48)
      local actions
      for i, label in ipairs(n.actions) do
        actions = actions or {}
        actions[label] = function()
          require("vimado.mcp.log").audit(("vimado_notify: action %d clicked"):format(i))
        end
      end
      local shown = naughty.notify{ appname = n.appname, title = n.title, text = n.text,
        preset = naughty.config.presets[n.preset], timeout = n.timeout, actions = actions, icon = icon }
      local found  -- only when an icon was asked for
      if n.icon then found = icon ~= nil end
      return { ok = true, result = { id = shown and shown.id, preset = n.preset, icon_found = found } }
    end,
  },
}
