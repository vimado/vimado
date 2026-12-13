-- vimado/skin.lua — the skin (manga | nahui) of a theme, and what differs per skin.
-- Pure: no AwesomeWM requires. The theme id prefix names the skin (design
-- README "Themes = skin × mode"), so there is no separate `skin` setting.
local S = {}

S.NAMES = { "manga", "nahui" }

-- behaviour that differs per skin. tag_inks: per-tag ANSI accent (manga);
-- nahui has one accent, the theme's `accent` role. titlebar_foot: a bottom
-- titlebar strip under each client (both skins since #321). app_hint: the
-- launcher rows' hint, a category word (manga) or GenericName (nahui, #248).
S.traits = {
  manga = { tag_inks = true, titlebar_foot = true, app_hint = "category" },
  nahui = { tag_inks = false, titlebar_foot = true, app_hint = "generic" },
}

-- chrome copy. A table per skin rather than one string transformed (design
-- README "Content"): nahui sentence case, no kaomoji; manga lowercase.
-- Every key must exist in both (spec/skin_spec.lua).
S.strings = {
  manga = {
    launcher_prompt = ">",
    empty           = "nothing here. (´-﹏-`；)",
    agent           = "agent",  -- wibar cell while an MCP agent is connected
    agent_denied    = "denied",     -- agent cell after a refused call (#93)
    agent_error     = "mcp error",  -- agent cell when the server didn't start
    agent_toast     = "agent",      -- head of the agent's toasts
    agent_closed    = "asked %s to close. (´-﹏-`；)",
    agent_started   = "started %s. (•ᴗ•)",
    agent_refused   = "%s was refused. %s (╯°□°)╯",
    agent_refused_n = "%d calls refused, last %s. %s (╯°□°)╯",
    refuse_allow    = "not in mcp.allow.",
    refuse_served   = "not served here (not a nested session).",
    refuse_mixed    = "not allowed or not served here.",
    osd_volume      = "vol",    -- OSD gauge names and muted readout (#83)
    osd_brightness  = "bri",
    osd_muted       = "mute",
    frozen          = "frozen",  -- titlebar word of a SIGSTOPped client (#169)
    freeze_refused  = "won't freeze this one: %s. (´-﹏-`；)",
    battery          = "battery",  -- head of the low-battery toasts (#84)
    battery_low      = "battery at %d%%. plug in. (´-﹏-`；)",
    battery_critical = "battery at %d%%. plug in now! (╯°□°)╯",
    battery_action   = "%s in 1 min.",  -- after battery_critical (#141)
    verb_suspend     = "suspend",       -- power.critical_action, in battery_action
    verb_hibernate   = "hibernate",
    verb_poweroff    = "power off",
    pal_windows      = "windows",  -- palette row sources (#167)
    pal_tags         = "lines",
    pal_procs        = "processes",
    pal_kill_1       = "kill %s",
    pal_kill_n       = "kill %s ×%d",
    pal_confirm      = "enter kills",
    pal_kill_none    = "no process %s. (´-﹏-`；)",
    pal_rename       = "name line %s",
    pal_rename_hint  = "rename <name>",
    pal_rename_clear = "clear the line's name",
    pal_line_move    = "move line %d to %d",
    pal_line_stays   = "line %d stays",
    -- :g (#231): the matched lines, as "2, 5, 7"
    pal_global_hint  = "g/pat/ d · y · m0 · m$ · fold: %d lines match",
    pal_global_bad   = "no command %s: d, y, m0, m$, fold",
    pal_global_none  = "no line matches",
    pal_global_d     = "cut lines %s",
    pal_global_y     = "copy lines %s",
    pal_global_m0    = "move lines %s to the top",
    ["pal_global_m$"] = "move lines %s to the bottom",
    pal_global_fold  = "fold lines %s",
    pal_lua          = "lua",  -- :lua / := (#270)
    pal_lua_run      = "run %s",
    pal_lua_eval     = "= %s",
    pal_lua_hint     = "lua <chunk> · = <expr>",
    pal_lua_error    = "lua error. (×_×)",
    pal_lua_result   = "lua",
    pal_ai           = "vimado ai",  -- ask / ai (#31)
    pal_ai_ask       = "ask vimado: %s",
    pal_ai_hint      = "ask <question> · ai <question>",
    prop_master      = "master",  -- client property labels (#320)
    prop_floating    = "floating",
    prop_sticky      = "sticky",
    prop_ontop       = "on top",
    prop_maximized   = "maximized",
    prop_fullscreen  = "fullscreen",
    prop_frozen      = "frozen",
    prop_marked      = "marked",
    prop_scratch     = "scratchpad",
    prop_agent       = "agent",
  },
  nahui = {
    launcher_prompt = "run »",
    empty           = "Nothing here yet.",
    agent           = "Agent",
    agent_denied    = "Denied",
    agent_error     = "MCP error",
    agent_toast     = "Agent",
    agent_closed    = "Asked %s to close.",
    agent_started   = "Started %s.",
    agent_refused   = "%s was refused. %s",
    agent_refused_n = "%d calls were refused, the last %s. %s",
    refuse_allow    = "It isn't in mcp.allow.",
    refuse_served   = "It isn't served here (needs VIMADO_NESTED=1).",
    refuse_mixed    = "They aren't allowed, or aren't served here.",
    osd_volume      = "Volume",
    osd_brightness  = "Brightness",
    osd_muted       = "Muted",
    frozen          = "frozen",  -- titlebar word of a SIGSTOPped client (#169)
    freeze_refused  = "Can't freeze this window: %s.",
    battery          = "Battery",  -- head of the low-battery toasts (#84)
    battery_low      = "Battery at %d%%. Plug in soon.",
    battery_critical = "Battery at %d%%. Plug in now.",
    battery_action   = "It will %s in a minute.",
    verb_suspend     = "suspend",
    verb_hibernate   = "hibernate",
    verb_poweroff    = "power off",
    pal_windows      = "Windows",
    pal_tags         = "Lines",
    pal_procs        = "Processes",
    pal_kill_1       = "Kill %s",
    pal_kill_n       = "Kill %s (%d processes)",
    pal_confirm      = "Enter kills",
    pal_kill_none    = "No process named %s.",
    pal_rename       = "Name line %s",
    pal_rename_hint  = "Rename <name>",
    pal_rename_clear = "Clear the line's name",
    pal_line_move    = "Move line %d to %d",
    pal_line_stays   = "Line %d stays",
    pal_global_hint  = "g/pat/ d · y · m0 · m$ · fold: %d lines match",
    pal_global_bad   = "No command %s: d, y, m0, m$, fold",
    pal_global_none  = "No line matches",
    pal_global_d     = "Cut lines %s",
    pal_global_y     = "Copy lines %s",
    pal_global_m0    = "Move lines %s to the top",
    ["pal_global_m$"] = "Move lines %s to the bottom",
    pal_global_fold  = "Fold lines %s",
    pal_lua          = "Lua",
    pal_lua_run      = "Run %s",
    pal_lua_eval     = "= %s",
    pal_lua_hint     = "Lua <chunk> · = <expr>",
    pal_lua_error    = "Lua error",
    pal_lua_result   = "Lua",
    pal_ai           = "vimado AI",
    pal_ai_ask       = "Ask vimado: %s",
    pal_ai_hint      = "ask <question> · ai <question>",
    prop_master      = "Master",
    prop_floating    = "Floating",
    prop_sticky      = "Sticky",
    prop_ontop       = "On top",
    prop_maximized   = "Maximized",
    prop_fullscreen  = "Fullscreen",
    prop_frozen      = "Frozen",
    prop_marked      = "Marked",
    prop_scratch     = "Scratchpad",
    prop_agent       = "Agent",
  },
}

-- client property glyphs (#320, design PropGlyphs). manga: a text glyph set in
-- the mono face. nahui: the id of a 24-grid line pictogram the runtime draws
-- (the id is the property id); it has no text glyph. Order and inks live in
-- vimado/clientprops.lua.
S.prop_glyphs = {
  manga = {
    master = "\u{2605}", floating = "\u{29C9}", sticky = "\u{25AA}", ontop = "\u{2303}",
    maximized = "\u{2922}", fullscreen = "\u{26F6}", frozen = "\u{2744}", marked = "\u{2713}",
    scratch = "\u{224B}", agent = "\u{21C4}",
  },
  nahui = {},
}

-- metrics a skin sets over the density table, per density. Only the spec's
-- known values: nahui's screen edge is 8px (gap-outer), manga's 10px; its
-- bar is 26px (wibar-h), manga's 28px. touch/tv bars are shared (density).
S.metrics = {
  nahui = { normal = { gap_outer = 8, wibar_height = 26 } },
}

-- "nahui-midnight" -> "nahui"; raises on an id with no known skin prefix
function S.of(theme)
  local prefix = type(theme) == "string" and theme:match("^(%l+)%-") or nil
  if not (prefix and S.traits[prefix]) then
    error(("vimado.skin: no skin for theme %q"):format(tostring(theme)), 2)
  end
  return prefix
end

function S.text(skin, key)
  local t = S.strings[skin]
  if not t then error(("vimado.skin: unknown skin %q"):format(tostring(skin)), 2) end
  local s = t[key]
  if not s then error(("vimado.skin: no string %q"):format(tostring(key)), 2) end
  return s
end

-- merge the skin's overrides for metrics.density into metrics, in place.
-- Call after density.apply (vimado.setup), which resets the gap keys; the
-- overrides are 96-dpi px like the density table, scaled by its dpi_scale.
function S.apply_metrics(metrics, skin)
  local over = (S.metrics[skin] or {})[metrics.density] or {}
  local f = metrics.dpi_scale or 1
  for k, v in pairs(over) do metrics[k] = math.max(1, math.floor(v * f + 0.5)) end
  return metrics
end

return S
