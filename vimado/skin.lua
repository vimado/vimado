-- vimado/skin.lua — the skin (manga | nahui) of a theme, and what differs per skin.
-- Pure: no AwesomeWM requires. The theme id prefix names the skin (design
-- README "Themes = skin × mode"), so there is no separate `skin` setting.
local S = {}

S.NAMES = { "manga", "nahui" }

-- behaviour that differs per skin. tag_inks: per-tag ANSI accent (manga);
-- nahui has one accent, the theme's `accent` role. app_hint: the
-- launcher rows' hint, a category word (manga) or GenericName (nahui, #248).
S.traits = {
  -- gutter: the strip's edge and section rules (px; manga 1.5px rounds to 2), the state bar
  -- (--wm-aux-mark, dpx), dashed rules (--wm-aux-rule-style); nahui: hairline, 2px, solid.
  -- bar_button_ink: the role of the bar's palette / keyboard buttons idle (#634); manga fg_2 is ink on the ink bar
  manga = { tag_inks = true, app_hint = "category", gutter_edge = 2, gutter_mark = 3, gutter_dashed = true,
            bar_button_ink = "task_fg_normal" },
  nahui = { tag_inks = false, app_hint = "generic", gutter_edge = 1, gutter_mark = 2, gutter_dashed = false,
            bar_button_ink = "fg_2" },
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
    pal_docs         = "docs",
    pal_help_open    = "open %s",
    pal_help_at      = "open %s at %s",
    pal_help_none    = "no doc %s. (´-﹏-`；)",
    -- reg (#596): vim's :registers
    pal_registers    = "registers",
    pal_reg_none     = "no register holds a window. (´-﹏-`；)",
    pal_reg_cut      = "%d cut",
    pal_reg_copied   = "%d copied",
    pal_reg_lines    = "lines",
    menu_docs_none   = "no docs under %s. (´-﹏-`；)",
    pal_line_move    = "move line %d to %d",
    pal_line_stays   = "line %d stays",
    -- :g (#231): the matched lines, as "2, 5, 7"
    pal_global_hint  = "g/pat/ d · y · m0 · m$ · fold · close: %d lines match",
    pal_global_bad   = "no command %s: d, y, m0, m$, fold, close",
    pal_global_none  = "no line matches",
    pal_global_d     = "cut lines %s",
    pal_global_y     = "copy lines %s",
    pal_global_m0    = "move lines %s to the top",
    ["pal_global_m$"] = "move lines %s to the bottom",
    pal_global_fold  = "fold lines %s",
    pal_global_close = "close the clients of lines %s",
    -- :delmarks (#807)
    pal_marks        = "marks",
    pal_delm         = "delete marks %s",
    pal_delm_all     = "delete every mark",
    pal_delm_none    = "no letter marks",
    pal_note_delm    = "enter deletes",
    -- closing more than one client asks first (#595): the palette row and the close? mode
    pal_confirm_close = "enter closes",
    close_ask        = "close %d clients?",
    close_run        = "close them",
    pal_lua          = "lua",  -- :lua / := (#270)
    pal_lua_run      = "run %s",
    pal_lua_eval     = "= %s",
    pal_lua_hint     = "lua <chunk> · = <expr>",
    pal_lua_error    = "lua error. (×_×)",
    pal_lua_result   = "lua",
    pal_ai           = "vimado ai",  -- ask / ai (#31)
    pal_ai_ask       = "ask vimado: %s",
    pal_ai_hint      = "ask <question> · ai <question>",
    pal_sh           = "shell",  -- :! and :term (#709)
    pal_sh_run       = "run %s",
    pal_sh_hint      = "!<command> · term <command>",
    pal_sh_note      = "output as a toast",
    pal_term         = "terminal",
    pal_term_run     = "%s in a new terminal",
    pal_term_open    = "a new terminal",
    pal_ex_history   = "history",
    pal_ex_note      = "tab completes",
    pal_sh_more      = "… %d more lines",
    pal_sh_exit      = "exit %d",
    pal_sh_signal    = "killed by signal %d",
    pal_sh_quiet     = "(no output)",
    prop_master      = "master",  -- client property labels (#320)
    prop_floating    = "floating",
    prop_docked      = "docked",
    prop_sticky      = "sticky",
    prop_ontop       = "on top",
    prop_maximized   = "maximized",
    prop_fullscreen  = "fullscreen",
    prop_frozen      = "frozen",
    prop_marked      = "marked",
    prop_scratch     = "scratchpad",
    prop_agent       = "agent",

    -- toasts and titles (#478)
    t_startup_error = "vimado · startup error",
    t_runtime_error = "vimado · runtime error",
    t_config        = "vimado · config",
    toast_ready     = "ink loaded · mod+r to launch",
    t_lines         = "lines",
    lines_cap       = "%d lines is the cap (max_lines)",
    line_pinned     = "line %d pinned",
    line_unpinned   = "line %d unpinned",
    t_screenshot    = "screenshot",
    t_shot_failed   = "screenshot failed",
    shot_no_window  = "no focused window",
    shot_missing    = "%s not installed",
    daynight_no_pair = "theme is not a day/night pair (docs/THEMES.md)",
    daynight_unknown = "day/night: unknown mode %q",
    daynight_already = "already %s: %s",
    daynight_ignored = "vimado-theme %s: theme is not a day/night pair (docs/THEMES.md)",
    t_macro         = "macro",
    macro_stopped   = "@%s stopped at step %d (%s): %s",
    macro_why_nothing = "it did nothing",
    macro_why_failed  = "it failed",
    macro_why_unbound = "nothing is bound to it",
    macro_why_launch  = "the launch was cancelled",
    macro_why_grabbed = "the keyboard is grabbed",
    macro_why_palette = "palette input isn't recorded; go on from here by hand",
    macro_none      = "no macro replayed yet",
    macro_empty     = "@%s is empty",
    t_media         = "media",
    media_no_library = "mpd has no library to search (is it running?)",
    media_library   = "library",
    media_search    = "search the library",
    media_note      = "enter plays",
    t_launch        = "launch",
    launch_missing  = "not installed (or NoDisplay): %s",
    launch_no_role  = "no role on %s",
    launch_failed   = "%s: %s failed: %s",
    t_client        = "client",
    t_scratch       = "scratch %s",
    t_keys          = "vimado · keys",
    t_rules         = "vimado · rules",
    t_reload_refused = "vimado: config.lua not reloaded",
    t_notifications = "vimado · notifications",
    -- palette chrome and menus (#478)
    pal_hint_all    = "run a program · a command · a keybinding",
    pal_hint_mode   = "a key of this mode",
    pal_search      = "search %s",
    pal_nomatch     = 'shiin. nothing matches "%s". シーン',
    pal_more        = "more %s",
    pal_note_jump   = "enter jumps",
    pal_note_put    = "enter puts",
    pal_note_move   = "enter moves · shift+enter copies",
    pal_note_ask    = "enter asks first",
    pal_note_cancel = "esc cancels",
    pal_line_hint   = "line %d",
    menu_apps       = "applications",
    menu_wm         = "awesome wm",
    menu_wm_note    = "right-click root",
    menu_keys       = "keybindings",
    menu_lines      = "lines",
    menu_launcher   = "open launcher",
    menu_palette    = "command palette",
    menu_layout     = "cycle layout",
    menu_gutter     = "toggle gutter",
    menu_restart    = "restart awesome",
    menu_daynight   = "day/night theme",
    menu_config     = "open vimado config",
    menu_files      = "files",
    menu_power      = "logout / shutdown",
    menu_tutor      = "vimado tutor",
    tutor_grab      = "press `ctrl+shift` first (again to release). until then your own desktop gets the keys.",
    tutor_mode      = "press `mod+;` first: it enters normal mode. until then the window gets the keys.",
    menu_osk        = "on-screen keyboard (osk)",
    osk_button      = "kbd",
    palette_button  = "cmd",
    launcher_ph     = "run a program",
    launcher_note   = "shift+enter in a terminal",
    dmenu_note      = "enter picks · shift+enter the text",
    act_close       = "close",
    act_mark        = "mark",
    act_line        = "move to line",
    act_client_mode = "client mode",
    act_freeze      = "freeze",
    act_thaw        = "thaw",
    act_on          = "on",
    act_off         = "off",
    act_now         = "now %s",
    act_new_line    = "new line",
    act_title_line  = "%s to line",
    act_line_ph     = "move to line",
    act_ph          = "client action",
    act_folded      = "folded",
    act_minimized   = "minimized",
    act_client_ph   = "client",
    mark_none       = "no marks",
    -- vimado AI (#478)
    ai_cancelled    = "cancelled.",
    ai_done         = "done.",
    ai_lua_done     = "lua executed.",
    ai_lua_syntax   = "lua syntax error: %s",
    ai_lua_runtime  = "lua runtime error: %s",
    ai_busy         = "still thinking...",
    ai_cleared      = "session cleared.",
    ai_error_title  = "vimado ai error",
    ai_ollama_title = "vimado ai: ollama error",
    ai_thinking     = "thinking...",
    ai_placeholder  = "window ops, apps, lines…",
    ai_send         = "»",
    -- power dialog (#488)
    power_head      = "power · session",
    power_title     = "really, clock out?",
    power_win_1     = "%d window",
    power_win_n     = "%d windows",
    power_tag_1     = "%d line",
    power_tag_n     = "%d lines",
    power_open      = "you have <b>%s</b> open on <b>%s</b>.",
    power_empty     = "nothing open. the desk is clean.",
    power_cancel    = "cancel",
    power_lock      = "lock",
    power_suspend   = "suspend",
    power_logout    = "logout",
    power_reboot    = "reboot",
    power_shutdown  = "shutdown",
    power_trial     = "just a trial window: didn't run `%s`. (´-﹏-`；)",
    mode_idle       = "insert",  -- the bar chip with no mode held (#581)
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
    pal_docs         = "Docs",
    pal_help_open    = "Open %s",
    pal_help_at      = "Open %s at %s",
    pal_help_none    = "No doc named %s.",
    pal_registers    = "Registers",
    pal_reg_none     = "No register holds a window.",
    pal_reg_cut      = "%d cut",
    pal_reg_copied   = "%d copied",
    pal_reg_lines    = "lines",
    menu_docs_none   = "No docs under %s.",
    pal_line_move    = "Move line %d to %d",
    pal_line_stays   = "Line %d stays",
    pal_global_hint  = "g/pat/ d · y · m0 · m$ · fold · close: %d lines match",
    pal_global_bad   = "No command %s: d, y, m0, m$, fold, close",
    pal_global_none  = "No line matches",
    pal_global_d     = "Cut lines %s",
    pal_global_y     = "Copy lines %s",
    pal_global_m0    = "Move lines %s to the top",
    ["pal_global_m$"] = "Move lines %s to the bottom",
    pal_global_fold  = "Fold lines %s",
    pal_global_close = "Close the clients of lines %s",
    pal_marks        = "Marks",
    pal_delm         = "Delete marks %s",
    pal_delm_all     = "Delete every mark",
    pal_delm_none    = "No letter marks",
    pal_note_delm    = "Enter deletes",
    pal_confirm_close = "Enter closes",
    close_ask        = "Close %d clients?",
    close_run        = "Close them",
    pal_lua          = "Lua",
    pal_lua_run      = "Run %s",
    pal_lua_eval     = "= %s",
    pal_lua_hint     = "Lua <chunk> · = <expr>",
    pal_lua_error    = "Lua error",
    pal_lua_result   = "Lua",
    pal_ai           = "vimado AI",
    pal_ai_ask       = "Ask vimado: %s",
    pal_ai_hint      = "ask <question> · ai <question>",
    pal_sh           = "Shell",  -- :! and :term (#709)
    pal_sh_run       = "Run %s",
    pal_sh_hint      = "!<command> · term <command>",
    pal_sh_note      = "Output as a toast",
    pal_term         = "Terminal",
    pal_term_run     = "%s in a new terminal",
    pal_term_open    = "A new terminal",
    pal_ex_history   = "History",
    pal_ex_note      = "Tab completes",
    pal_sh_more      = "… %d more lines",
    pal_sh_exit      = "Exit %d",
    pal_sh_signal    = "Killed by signal %d",
    pal_sh_quiet     = "(No output)",
    prop_master      = "Master",
    prop_floating    = "Floating",
    prop_docked      = "Docked",
    prop_sticky      = "Sticky",
    prop_ontop       = "On top",
    prop_maximized   = "Maximized",
    prop_fullscreen  = "Fullscreen",
    prop_frozen      = "Frozen",
    prop_marked      = "Marked",
    prop_scratch     = "Scratchpad",
    prop_agent       = "Agent",

    -- toasts and titles (#478)
    t_startup_error = "Startup error",
    t_runtime_error = "Runtime error",
    t_config        = "Config",
    toast_ready     = "Ready. Press mod+r to launch an app.",
    t_lines         = "Lines",
    lines_cap       = "You can have at most %d lines (max_lines).",
    line_pinned     = "Line %d pinned",
    line_unpinned   = "Line %d unpinned",
    t_screenshot    = "Screenshot",
    t_shot_failed   = "Screenshot failed",
    shot_no_window  = "No window is focused.",
    shot_missing    = "%s isn't installed.",
    daynight_no_pair = "Your theme isn't a day/night pair (docs/THEMES.md).",
    daynight_unknown = "Unknown day/night mode %q.",
    daynight_already = "Already in %s mode: %s.",
    daynight_ignored = "vimado-theme %s: your theme isn't a day/night pair (docs/THEMES.md).",
    t_macro         = "Macro",
    macro_stopped   = "Macro @%s stopped at step %d (%s): %s",
    macro_why_nothing = "nothing happened",
    macro_why_failed  = "it failed",
    macro_why_unbound = "no key is bound to it",
    macro_why_launch  = "you cancelled the launch",
    macro_why_grabbed = "another program holds the keyboard",
    macro_why_palette = "the palette's input isn't recorded; carry on by hand",
    macro_none      = "No macro has been replayed yet.",
    macro_empty     = "Register @%s is empty.",
    t_media         = "Media",
    media_no_library = "mpd has no library to search. Is it running?",
    media_library   = "Library",
    media_search    = "Search the library",
    media_note      = "Enter plays",
    t_launch        = "Launch",
    launch_missing  = "Not installed, or hidden by NoDisplay: %s",
    launch_no_role  = "No role on %s",
    launch_failed   = "%s: %s failed to start: %s",
    t_client        = "Client",
    t_scratch       = "Scratchpad %s",
    t_keys          = "Keys",
    t_rules         = "Rules",
    t_reload_refused = "config.lua wasn't reloaded",
    t_notifications = "Notifications",
    -- palette chrome and menus (#478)
    pal_hint_all    = "Run a program, a command or a keybinding",
    pal_hint_mode   = "A key of this mode",
    pal_search      = "Search %s",
    pal_nomatch     = 'Nothing matches "%s".',
    pal_more        = "More %s",
    pal_note_jump   = "Enter jumps",
    pal_note_put    = "Enter puts",
    pal_note_move   = "Enter moves, Shift+Enter copies",
    pal_note_ask    = "Enter asks first",
    pal_note_cancel = "Esc cancels",
    pal_line_hint   = "Line %d",
    menu_apps       = "Applications",
    menu_wm         = "Awesome WM",
    menu_wm_note    = "Right-click the desktop",
    menu_keys       = "Keybindings",
    menu_lines      = "Lines",
    menu_launcher   = "Open launcher",
    menu_palette    = "Command palette",
    menu_layout     = "Cycle layout",
    menu_gutter     = "Toggle gutter",
    menu_restart    = "Restart Awesome",
    menu_daynight   = "Day/night theme",
    menu_config     = "Open vimado config",
    menu_files      = "Files",
    menu_power      = "Log out or shut down",
    menu_tutor      = "Vimado tutor",
    tutor_grab      = "Press `Ctrl+Shift` first (again to release). Until then your own desktop gets the keys.",
    tutor_mode      = "Press `mod+;` first: it enters normal mode. Until then the window gets the keys.",
    menu_osk        = "On-screen keyboard (osk)",
    osk_button      = "kbd",
    palette_button  = "cmd",
    launcher_ph     = "Run a program",
    launcher_note   = "Shift+Enter runs it in a terminal",
    dmenu_note      = "Enter picks, Shift+Enter uses your text",
    act_close       = "Close",
    act_mark        = "Mark",
    act_line        = "Move to line",
    act_client_mode = "Client mode",
    act_freeze      = "Freeze",
    act_thaw        = "Thaw",
    act_on          = "On",
    act_off         = "Off",
    act_now         = "Now %s",
    act_new_line    = "New line",
    act_title_line  = "%s to line",
    act_line_ph     = "Move to line",
    act_ph          = "Client action",
    act_folded      = "Folded",
    act_minimized   = "Minimized",
    act_client_ph   = "Client",
    mark_none       = "No marks",
    -- vimado AI (#478)
    ai_cancelled    = "Cancelled.",
    ai_done         = "Done.",
    ai_lua_done     = "Lua executed.",
    ai_lua_syntax   = "Lua syntax error: %s",
    ai_lua_runtime  = "Lua runtime error: %s",
    ai_busy         = "Still thinking",
    ai_cleared      = "Session cleared.",
    ai_error_title  = "vimado AI error",
    ai_ollama_title = "vimado AI: Ollama error",
    ai_thinking     = "Thinking",
    ai_placeholder  = "Window ops, launch apps, manage lines…",
    ai_send         = "→",
    -- power dialog (#488)
    power_head      = "Session",
    power_title     = "End your session?",
    power_win_1     = "%d window",
    power_win_n     = "%d windows",
    power_tag_1     = "%d line",
    power_tag_n     = "%d lines",
    power_open      = "Logging out, rebooting or shutting down closes <b>%s</b> on <b>%s</b>. Unsaved work in them is lost.",
    power_empty     = "Nothing is open.",
    power_cancel    = "Cancel",
    power_lock      = "Lock",
    power_suspend   = "Suspend",
    power_logout    = "Log out",
    power_reboot    = "Reboot",
    power_shutdown  = "Shut down",
    power_trial     = "This is only a trial window: `%s` was not run.",
    mode_idle       = "Insert",
  },
}

-- client property glyphs (#320, design PropGlyphs). manga: a text glyph set in
-- the mono face. nahui: the id of a 24-grid line pictogram the runtime draws
-- (the id is the property id); it has no text glyph. Order and inks live in
-- vimado/clientprops.lua.
S.prop_glyphs = {
  manga = {
    master = "\u{2605}", floating = "\u{29C9}", docked = "\u{228F}", sticky = "\u{25AA}", ontop = "\u{2303}",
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

-- the skin of the running theme: palette.apply sets it, so modules that have no
-- palette to ask (pure ones included) read S.t(key). manga until then (busted).
S.active = "manga"
function S.use(skin) S.active = skin end

function S.text(skin, key)
  local t = S.strings[skin]
  if not t then error(("vimado.skin: unknown skin %q"):format(tostring(skin)), 2) end
  local s = t[key]
  if not s then error(("vimado.skin: no string %q"):format(tostring(key)), 2) end
  return s
end

-- S.text for the active skin
function S.t(key) return S.text(S.active, key) end

-- a key's label (lower-case in the keytables and the hint strip) as a palette
-- row or menu entry words it: nahui in sentence case, manga as it is. The
-- project's name stays lower-case.
function S.row_label(skin, label)
  if skin ~= "nahui" or label:find("^vimado%f[%A]") then return label end
  return (label:gsub("^%l", string.upper))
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
