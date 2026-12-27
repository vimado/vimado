-- vimado/knobs.lua — what each `config.lua` knob is, for the reference (docs/CONFIG.md, `make gen-config`;
-- #815). Pure data, no requires; nothing at runtime loads it. vimado/knobref.lua reads it,
-- spec/knobs_spec.lua holds it to what vimado accepts.
--
-- Nothing the code already holds is repeated here. Defaults are read from vimado/defaults.lua, the
-- live-over-MCP mark from settings.LIVE, and "vimado.zen#SCOPES" points at a module's field (a dotted
-- path): a value list, a key set or a default kept elsewhere. An entry:
--   text      one or two sentences; the why and the examples belong in the guide
--   guide     its anchor in docs/CUSTOMIZING.md, or "ai.md#configuration"
--   type      "a|b" of: boolean, true, false, string, number, whole number, table, list, function.
--             Left out: the default's type, or settings.EITHER / OPTIONAL
--   of        what a list holds ("list of class names"); form: a string's format
--   values    the strings it takes (pointer, or a list when only a check's code has them);
--             items: the strings a list takes
--   min, max  bounds, inclusive
--   default   pointer to a default outside vimado/defaults.lua; required = true: none, must be set
--   unset     what happens without a value (each entry without a default has one)
--   fields    nested entries, each { "name", ... }; keys: pointer to the set vimado accepts (left out:
--             the default's own keys), or roles = { matcher = pointer, effect = pointer }
--   map       the fields belong to each entry of a map you name: "<name>"
--   names     pointer to the accepted keys, listed by name; fields may then describe some of them
--   free      why any key is accepted
local BOTH = "string|list"

-- { label, run }: an action of yours (#288)
local function action(extra)
  local out = {
    { "label", type = "string", required = true, text = "The text in the keyhint, the palette and `Zs`." },
    { "run", type = "function|string|list", of = "strings", required = true,
      text = "`function(ctx)`, a shell command (`sh -c`) or an argv list." },
  }
  out[3] = extra
  return out
end

-- a wallpaper_images value: a path, or a directory to rotate (#289)
local function image(name, text)
  return { name, type = "string|table", keys = "vimado.wallrotate#KEYS", text = text, fields = {
    { "dir", type = "string", required = true, text = "The directory whose images rotate." },
    { "portrait", type = "string", unset = "`dir` serves every screen",
      text = "The directory for screens taller than wide." },
    { "interval", type = "whole number", min = "vimado.wallrotate#MIN_INTERVAL",
      default = "vimado.wallrotate#DEFAULTS.interval", text = "Seconds between images." },
    { "order", type = "string", values = "vimado.wallrotate#ORDERS", default = "vimado.wallrotate#DEFAULTS.order",
      text = "`random` never shows the same image twice in a row." },
    { "recursive", type = "boolean", unset = "only the top level is listed", text = "Search subfolders too." },
  } }
end

-- one side of the bar (#650)
local function slot(name, text)
  return { name, type = "list", of = "cell ids, `cells` names or `function(ctx)`", items = "vimado.barslots#IDS", text = text }
end

return {
  ai = {
    text = "vimado AI, a chat with a local Ollama (`mod+g`). `true` takes the defaults; a table overrides some.",
    guide = "ai.md#configuration",
    fields = {
      { "keybinding", type = "list", of = "a modifier and a key", unset = "`{ modkey, \"g\" }`", text = "Toggles the chat." },
      { "ollama", type = "table", default = "vimado.ai.config#defaults.ollama", text = "The server and the model.", fields = {
        { "host", type = "string", default = "vimado.ai.config#defaults.ollama.host", text = "Its address." },
        { "port", type = "number", min = 1, max = 65535, default = "vimado.ai.config#defaults.ollama.port", text = "Its port." },
        { "model", type = "string", default = "vimado.ai.config#defaults.ollama.model", text = "Any model loaded in Ollama." },
        { "timeout", type = "number", default = "vimado.ai.config#defaults.ollama.timeout",
          text = "Seconds a request may take, above 0." },
        { "history_limit", type = "number", min = 1, default = "vimado.ai.config#defaults.ollama.history_limit",
          text = "Past messages sent to the model, at most." },
        { "api", type = "string", values = { "ollama", "openai" }, default = "vimado.ai.config#defaults.ollama.api",
          text = "`/api/chat` or `/v1/chat/completions`." },
        { "max_tokens", type = "number", default = "vimado.ai.config#defaults.ollama.max_tokens", text = "Cap on a reply's length." },
      } },
      { "widget", type = "table", default = "vimado.ai.config#defaults.widget", text = "The chat's look.", fields = {
        { "type", type = "string", values = { "full", "simple" }, default = "vimado.ai.config#defaults.widget.type",
          text = "`full`: a floating panel; `simple`: a one-line prompt for your own `rc.lua`." },
        { "width", type = "number", default = "vimado.ai.config#defaults.widget.width", text = "px; `full` only." },
        { "height", type = "number", default = "vimado.ai.config#defaults.widget.height", text = "px; `full` only." },
        { "prompt", type = "string", unset = "vimado's own mark", text = "The text before the input." },
      } },
      { "spec_path", type = "string", unset = "the bundled one", text = "Your own AwesomeWM API reference for the model." },
    },
  },
  autostart = {
    type = "list", of = "shell strings or argv lists", guide = "autostart",
    text = "Your own commands, run once per session, not again on a restart.",
  },
  battery = {
    text = "Percent left, while discharging, at which the battery cell alerts and a toast shows. "
      .. "`critical` must not be above `low`.",
    guide = "battery",
    fields = {
      { "low", type = "whole number", min = 0, max = 100, text = "The first alert." },
      { "critical", type = "whole number", min = 0, max = 100, text = "The toast that stays; `power.critical_action` follows." },
    },
  },
  cells = {
    type = "list", of = "cells", guide = "user-cells", keys = "vimado.usercells#FIELDS",
    text = "Polled cells of your own, placed by name in `wibar.left` / `center` / `right` or `gutter_sections`.",
    fields = {
      { "name", type = "string", required = true, form = "letters, digits, `_`, `-`",
        text = "What you place it by, and its label. Not a built-in id." },
      { "command", type = "list", of = "strings", unset = "`fn` is required", text = "An argv list, run without a shell." },
      { "fn", type = "function", unset = "`command` is required", text = "`fn(ctx)`, instead of `command`; hands its output to `ctx.report`." },
      { "interval", type = "number", min = 1, default = "vimado.usercells#DEFAULT_INTERVAL", text = "Seconds between runs." },
      { "parse", type = "function", unset = "the output's first non-blank line shows",
        text = "`parse(ctx)` turns the output into text, or `{ text, alert, level }`." },
    },
  },
  client_actions = {
    type = "false|list", of = "action ids", items = "vimado.clientactions#IDS", guide = "client_actions",
    text = "What a middle-click on a task or a minimap cell lists for that client, in this order. `false` turns it off.",
  },
  client_rules = {
    type = "list", of = "rules", guide = "client_rules", keys = "vimado.client_rules#RULE_KEYS",
    text = "Window rules added after vimado's own, every name and value checked.",
    fields = {
      { "rule", type = "table", names = "vimado.client_rules#MATCHERS", unset = "not looked at",
        text = "Every matcher in it must match. Each is a string or a list of strings." },
      { "rule_any", type = "table", names = "vimado.client_rules#MATCHERS", unset = "not looked at", text = "One matcher in it is enough." },
      { "except", type = "table", names = "vimado.client_rules#MATCHERS", unset = "excludes none", text = "Excludes a client every matcher matches." },
      { "except_any", type = "table", names = "vimado.client_rules#MATCHERS", unset = "excludes none", text = "Excludes a client one matcher matches." },
      { "properties", type = "table", names = "vimado.client_rules#PROPERTIES", required = true,
        text = "What a matching client gets; a property left out is awesome's choice.", fields = {
          { "x", text = "Left edge, px." },
          { "y", text = "Top edge, px." },
          { "width", text = "Width, px." },
          { "height", text = "Height, px." },
          { "border_width", text = "Border width, px." },
          { "border_color", text = "Border colour, `#rrggbb`." },
          { "opacity", text = "0 to 1." },
          { "floating", text = "Float it, or keep it tiled." },
          { "ontop", text = "Above every other client." },
          { "above", text = "Above the normal clients." },
          { "below", text = "Below the normal clients." },
          { "maximized", text = "Fill the workarea." },
          { "maximized_vertical", text = "Fill the workarea's height." },
          { "maximized_horizontal", text = "Fill the workarea's width." },
          { "fullscreen", text = "Cover the whole screen." },
          { "sticky", text = "Show on every line." },
          { "hidden", text = "Keep it off screen." },
          { "minimized", text = "Start minimized." },
          { "urgent", text = "Mark it urgent." },
          { "skip_taskbar", text = "Leave it out of the tasklist." },
          { "titlebars_enabled", text = "Give it titlebars." },
          { "size_hints_honor", text = "Keep the size steps the app asks for." },
          { "honor_size_hints", text = "Accepted, but awesome 4.3 does nothing with it; use `size_hints_honor`." },
          { "focus", text = "Focus it when it appears." },
          { "raise", text = "Raise it when it appears." },
          { "master", text = "Accepted, but awesome 4.3 does nothing with it." },
          { "slave", text = "Accepted, but awesome 4.3 does nothing with it." },
          { "new_tag", text = "Open it on a new line of its own." },
          { "switch_to_tags", text = "Switch to the line it lands on." },
          { "screen", type = "number|string", unset = "awesome's choice", text = "A screen index or an output name." },
          { "placement", type = "string", values = "vimado.client_rules#PLACEMENTS", unset = "vimado's own", text = "Where the client goes on its screen." },
        } },
    },
  },
  density = {
    values = "vimado.density#NAMES", guide = "density",
    text = "Bar height, hit targets, chrome font, gaps and borders.",
  },
  dmenu = {
    text = "Serve the palette as dmenu to `bin/vimado-dmenu`. `false`: the script falls back to dmenu or rofi.",
    guide = "dmenu",
  },
  dock = {
    text = "A client docked to a screen edge (client mode `z p`, then `h` / `j` / `k` / `l`).",
    guide = "dock", keys = "vimado.dock#KEYS",
    fields = {
      { "size", min = "vimado.dock#MIN_SIZE", max = "vimado.dock#MAX_SIZE",
        text = "The fraction of the workarea a tiled client takes; a floating one keeps its size." },
      { "snap", text = "Also dock a floating client the mouse drops near an edge." },
    },
  },
  docs = {
    type = "table", guide = "docs", keys = "vimado.help#KEYS",
    text = "How vimado opens its own docs (`Zh`, the palette's `help`), in the `terminal`.",
    fields = {
      { "viewer", type = "string", unset = "`$PAGER`, else `less -R`",
        text = "A pager or markdown viewer. The path goes where `%s` stands, else last. No shell runs." },
    },
  },
  editor = { text = "The editor vimado opens, in the `terminal`: the launch letter `e`, the palette, `Zc`.", guide = "terminal" },
  file_manager = { text = "\"Files\" in the desk menu and the palette. Any command, not empty.", guide = "file_manager" },
  fold = {
    names = "vimado.fold#IDS", guide = "fold",
    text = "Which monitoring widgets start folded (`Zf` opens them all). `false` keeps one open.",
  },
  global_ink = { values = "vimado.palette#ansi", guide = "global_ink", text = "The ink of every line not given its own." },
  gtk = { text = "Theme GTK 3, GTK 4 and libadwaita apps from the theme and the ink.", guide = "gtk" },
  gutter = {
    type = "boolean|string", values = { "auto" }, guide = "gutter",
    text = "The side bar. `\"auto\"` shows it with two or more lines that hold clients; `true` / `false` set how it starts.",
  },
  gutter_sections = {
    of = "section ids, `cells` names or `function(ctx)`", items = "vimado.aux#SECTIONS", guide = "gutter_sections",
    text = "The gutter's sections in order, each once. Those after `\"taglist\"` sit at its end.",
  },
  gutter_side = { values = { "left", "right" }, guide = "gutter_side", text = "The side gutter's screen edge." },
  init = {
    type = "list", of = "functions", guide = "init",
    text = "Your startup code: each `fn(ctx)` runs after vimado's setup, on every start and restart.",
  },
  insets = {
    keys = "vimado.inset#KEYS", guide = "insets",
    text = "GUI clients sit in a tone mat, set off from terminals. `true` takes the default list, `false` draws no mat.",
    fields = {
      { "terminals", of = "class names",
        text = "The classes that are terminals, beside the `terminal` knob's. Any case." },
    },
  },
  keyhint = {
    keys = "vimado.settings#KEYHINT_KEYS", guide = "keyhint",
    text = "Key hints: `true` is a strip at the bottom; a table picks a panel and what opens it.",
    fields = {
      { "show", type = "string", values = "vimado.settings#KEYHINT_SHOW", default = "vimado.settings#KEYHINT_DEFAULT_SHOW",
        text = "The strip (`always`), or the mode's keys after a wait (`timeout`), on a key (`key`) or in the palette (`palette`)." },
      { "timeout", type = "number", default = "vimado.settings#KEYHINT_TIMEOUT", text = "Milliseconds without a key, above 0." },
      { "key", type = "string", form = "a key that types nothing", default = "vimado.settings#KEYHINT_KEY",
        text = "Toggles the panel in any mode." },
    },
  },
  keys = {
    guide = "keys", unset = "every key as in [KEYBINDINGS.md](KEYBINDINGS.md)", map = "<id>", keys = "vimado.settings#ACTION_KEYS",
    free = "ids are key descriptions or combos",
    text = "Global keys. An id (its description in `Zs`) maps to another combo or `false`; "
      .. "a combo maps to a key path (`{ \"Z\", \"s\" }`) or to an action of yours, with the fields below.",
    fields = action(),
  },
  kitty = { text = "Theme kitty from the theme and the ink. Needs `include vimado.conf` in `kitty.conf`.", guide = "kitty" },
  launch = {
    guide = "your-own-letters", unset = "the roles alone", names = "vimado.launchroles#ROLES",
    free = "any letter is a key too",
    text = "The launch letters (`s`): a letter or a role maps to a desktop ID, a shell line, an argv list or `false`.",
  },
  launcher_cmd = { text = "A shell line `mod+r` runs instead of vimado's launcher.", guide = "terminal",
    unset = "the palette lists the installed apps" },
  layers = { text = "Floating clients are lifted and sticky ones pinned.", guide = "layers" },
  line_rules = {
    type = "list", of = "rules", guide = "line_rules", keys = "vimado.lines#RULE_FIELDS",
    text = "Route a new client to a named line, made if missing. The first rule that matches wins; "
      .. "one of `class`, `instance`, `role` is required.",
    fields = {
      { "class", type = BOTH, of = "strings", unset = "not looked at", text = "`WM_CLASS`'s class, exactly, any case." },
      { "instance", type = BOTH, of = "strings", unset = "not looked at", text = "`WM_CLASS`'s instance, exactly, any case." },
      { "role", type = BOTH, of = "strings", unset = "not looked at", text = "`WM_WINDOW_ROLE`, exactly." },
      { "line", type = "string", required = true, text = "The line's name." },
      { "pinned", type = "boolean", unset = "the line goes once empty", text = "Keep the line when empty." },
      { "follow", type = "boolean", unset = "the view stays", text = "View the line when a client goes there." },
    },
  },
  long_press = {
    type = "boolean|string", values = { "auto" }, guide = "long_press",
    text = "A held button 1 on the chrome acts as its right click. `\"auto\"`: at touch and tv densities.",
  },
  max_lines = {
    type = "whole number", min = 1, max = 100, guide = "max_lines",
    text = "Lines per screen at most, a guard against runaway growth.",
  },
  mcp = {
    keys = "vimado.mcp.policy#KEYS", guide = "mcp",
    text = "Let an agent see and drive the session over MCP. `true` takes the default tiers.",
    fields = {
      { "allow", type = "list", of = "tier or tool names", items = "vimado.mcp.policy#ORDER", default = "vimado.mcp.policy#DEFAULT_ALLOW",
        text = "What the agent may use ([tiers](mcp.md))." },
    },
  },
  minimap = {
    text = "The gutter's minimap cells.", guide = "minimap",
    fields = {
      { "labels", type = "list", of = "rules or `function(ctx)`", keys = "vimado.settings#LABEL_KEYS",
        text = "Label rules, the first match wins. Without one a cell shows the class initial.", fields = {
          { "class", type = "string", unset = "`program` is required", text = "The window class, exactly, any case." },
          { "name", type = "string", unset = "any title", form = "a Lua pattern", text = "Searched in the title." },
          { "program", type = "string", unset = "`class` is required", text = "The program a `terminal` runs; without `class` and `name`." },
          { "label", type = "string", required = true, form = "1-2 columns", text = "What the cell shows." },
        } },
      { "rows", type = "whole number", min = 1, text = "Rows a line's cells wrap to before `+n`." },
      { "cols", type = "whole number", min = 1, max = 8, text = "Cells a row; the gutter's width follows." },
      { "marks", type = "boolean|function", text = "Show a client's mark letter on its cell." },
      { "line_names", type = "string", values = { "off", "named" }, text = "`named`: a line you named shows its name under its number." },
    },
  },
  modal = {
    keys = "vimado.settings#MODAL_KEYS", guide = "modal-layer",
    text = "The vim-like modes. `false` leaves only the global keys that complete an action.",
    fields = {
      { "key", type = "string", form = "a combo", unset = "`modkey` + `semicolon`", text = "Enters normal mode." },
      { "reveal", type = "boolean", default = "vimado.settings#MODAL_DEFAULTS.reveal", text = "Raise the bars over a fullscreen client while a mode holds." },
      { "bar_edge", type = "boolean", default = "vimado.settings#MODAL_DEFAULTS.bar_edge", text = "The focused screen's bar edge takes the mode's colour." },
    },
  },
  mode_keys = {
    guide = "mode_keys", unset = "vimado's keys alone", names = "vimado.settings#USER_MODES",
    text = "Your own keys in vimado's modes: a mode maps keys to actions, or to sub-states (`{ label, <key> = ... }`).",
    map = "<mode>.<key>", keys = "vimado.settings#MODE_ACTION_KEYS",
    fields = action{ "global", type = "string|false", form = "a combo", unset = "normal mode's root keys get `mod` + the key",
      text = "The action's global combo; `false` for none." },
  },
  modes = {
    guide = "modes", unset = "vimado's modes alone", map = "<name>", keys = "vimado.settings#MODE_FIELDS",
    free = "you name the modes: letters, digits, `_`, `-`",
    text = "Whole modes of your own, by name.",
    fields = {
      { "label", type = "string", unset = "the mode's name", text = "The word on the bar's chip and in the keyhint." },
      { "enter", type = "string|list", of = "key names", required = true,
        text = "A combo, or a key path under normal mode (`{ \"Z\", \"m\" }`)." },
      { "timeout", type = "number", unset = "it stays until Escape", text = "Seconds without a key before the mode leaves, above 0." },
      { "keys", type = "table", required = true, map = "<key>", free = "you pick the keys", keys = "vimado.settings#USER_MODE_ACTION",
        text = "Actions and sub-states, as in `mode_keys`.",
        fields = action{ "exit", type = "boolean", unset = "the mode stays", text = "Leave the mode after the action." } },
    },
  },
  modkey = { text = "The modifier vimado's keys start with: `Mod4` is Super, `Mod1` Alt.", guide = "modkey" },
  notifications = {
    text = "Per-app notification rules, and a toast template per skin.", guide = "notifications", keys = "vimado.notifyrules#KEYS",
    fields = {
      { "rules", type = "list", of = "rules", text = "The first rule whose matchers all hold wins; one without matchers matches every toast.",
        roles = { matcher = "vimado.notifyrules#MATCHERS", effect = "vimado.notifyrules#EFFECTS" },
        fields = {
          { "app", type = "string", unset = "any", text = "The sender's app name, exactly (`notify-send -a`). vimado's own toasts have none." },
          { "title", type = "string", unset = "any", form = "a Lua pattern", text = "Searched in the title." },
          { "urgency", type = "string", unset = "any", values = "vimado.notifyrules#URGENCIES", text = "The D-Bus hint; `normal` when the sender sets none." },
          { "preset", type = "string", unset = "the sender's urgency", values = "vimado.notifyrules#URGENCIES",
            text = "The look and default timeout of that urgency; `critical` stays until clicked." },
          { "ink", type = "string", unset = "the look's own", values = "vimado.palette#ansi",
            text = "The toast's accent (dot, ✦, critical frame; nahui's edge and tile)." },
          { "timeout", type = "number", unset = "the sender's or the preset's", min = 0, text = "Seconds on screen; `0` stays." },
          { "ignore", type = "boolean", unset = "it shows", text = "Drop the toast; the sender still gets an id." },
        } },
      { "template", type = "table", names = "vimado.skin#NAMES",
        text = "By skin, a `function(ctx)` that returns the toast's widget, or `nil` for vimado's." },
    },
  },
  osk = {
    text = "The on-screen keyboard (`Zk`).", guide = "on-screen-keyboard", keys = "vimado.osk#KEYS",
    fields = {
      { "enabled", text = "`false` drops the toggle, the palette row and the bar button." },
      { "layout", values = "vimado.osk#LAYOUTS", text = "vimado's own keyboard's layout." },
      { "cmd", type = BOTH, of = "strings", unset = "vimado's own keyboard",
        text = "An external keyboard instead: a program name or an argv list." },
    },
  },
  palette = {
    text = "The command palette.", guide = "palette",
    fields = {
      { "lua", text = "The `lua <chunk>` and `= <expr>` queries run Lua inside awesome." },
      { "shell", text = "The `!<command>` and `term <command>` queries." },
      { "launcher_run", text = "Enter on launcher text that matches nothing runs it by `sh -c`." },
      { "view", type = "string|table", values = "vimado.palettegrid#VIEWS", names = "vimado.palettegrid#SOURCES",
        text = "Pick lists as rows or as a grid of cells: one string for all, or a table by source. A source left out keeps its default; `dmenu` and `media` are lists." },
    },
  },
  power = {
    text = "The power dialog's shell commands, and the idle and battery actions. Logout always runs `awesome.quit()`.",
    guide = "power",
    fields = {
      { "lock", text = "Locks the session." },
      { "suspend", text = "Suspends; `suspend_after` and `critical_action` run it too." },
      { "reboot", text = "Restarts the machine." },
      { "shutdown", text = "Powers off; `critical_action = \"poweroff\"` runs it too." },
      { "idle", type = "whole number", min = 0, text = "Seconds of inactivity before the session locks; `0` never." },
      { "blank", type = "whole number", min = 0, text = "Seconds of inactivity before the screen turns off; `0` never." },
      { "suspend_after", type = "whole number", min = 0, text = "Seconds after the idle lock before `suspend` runs; `0` never. Needs `idle` above 0." },
      { "critical_action", type = "string|false", values = "vimado.settings#CRITICAL_ACTIONS",
        text = "What runs once the battery is below `battery.critical`." },
    },
  },
  qt = { text = "Theme Qt 6 apps through qt6ct. Needs `QT_QPA_PLATFORMTHEME=qt6ct` in the session.", guide = "qt" },
  reload_on_save = {
    text = "Restart awesome when `config.lua`, or a module it required, is saved and validates.", guide = "reload_on_save",
  },
  rules = {
    type = "list", of = "rules", guide = "rules", keys = "vimado.rawrules#KEYS",
    text = "Raw awful rules, after `client_rules`. Only their shape is checked; prefer `client_rules`.",
    fields = {
      { "rule", type = "table", unset = "not looked at", free = "awesome's matchers, unchecked", text = "Every matcher must match." },
      { "rule_any", type = "table", unset = "not looked at", free = "awesome's matchers, unchecked", text = "One match is enough." },
      { "except", type = "table", unset = "excludes none", free = "awesome's matchers, unchecked", text = "Excludes a full match." },
      { "except_any", type = "table", unset = "excludes none", free = "awesome's matchers, unchecked", text = "Excludes any match." },
      { "properties", type = "table", unset = "sets none", free = "awesome's properties, unchecked", text = "What a matching client gets." },
      { "callback", type = "function", unset = "none runs", text = "`function(c)`, run guarded." },
    },
  },
  scratch = {
    guide = "scratchpads", unset = "no scratchpads", map = "<name>", keys = "vimado.scratch#FIELDS",
    free = "you name the scratchpads: letters, digits, `_`, `-`",
    text = "Scratchpads: single windows a key shows and hides (`` ` `` then the entry's `key`).",
    fields = {
      { "key", type = "string", required = true, form = "one character", text = "The key after `` ` ``." },
      { "cmd", type = "string", required = true, text = "Run without a shell (quotes group words); `%line` is the line's label." },
      { "class", type = "string", unset = "the spawned window alone", text = "Also claim a window by its class; with `instance`, both must match." },
      { "instance", type = "string", unset = "the spawned window alone", text = "Also claim a window by its instance." },
      { "placement", type = "string", values = "vimado.scratch#PLACEMENTS", default = "vimado.scratch#DEFAULTS.placement",
        text = "Where it shows, centred horizontally." },
      { "width", type = "number", default = "vimado.scratch#DEFAULTS.width",
        text = "Above 0. Up to `1`: a fraction of the workarea; above: px, scaled with density and DPI." },
      { "height", type = "number", default = "vimado.scratch#DEFAULTS.height", text = "As `width`." },
      { "sticky", type = "boolean", default = "vimado.scratch#DEFAULTS.sticky",
        text = "On every line; `false` moves it to the current line when shown. With `per_line` it starts as `false`." },
      { "ontop", type = "boolean", default = "vimado.scratch#DEFAULTS.ontop", text = "Above tiled windows." },
      { "opacity", type = "number", max = 1, unset = "opaque, or what the app sets", text = "Above 0." },
      { "per_line", type = "boolean", default = "vimado.scratch#DEFAULTS.per_line", text = "One instance per line, keyed by its label." },
      { "hide_on_unfocus", type = "boolean", default = "vimado.scratch#DEFAULTS.hide_on_unfocus",
        text = "Hide it when another window takes the focus; its key shows it again." },
    },
  },
  screenshot_cmd = { text = "A shell command that replaces Print's action.", guide = "screenshot_cmd",
    unset = "Print saves a region" },
  scroll = {
    text = "The scroll layout's column strip.", guide = "scroll-layout", keys = "vimado.scroller#KEYS",
    fields = {
      { "edge", values = "vimado.scroller#EDGES",
        text = "`tabs`: whole columns only, a tab where more are hidden; `cut`: a column may straddle the edge (one screen only)." },
      { "widths", of = "fractions above 0, up to 1", text = "The column widths `z H` / `z L` step through." },
      { "sidescrolloff", type = "whole number", min = 0, text = "Columns kept visible beside the focused one." },
    },
  },
  show_margin_notes = { text = "The page mark in the top-right margin (manga).", guide = "show_registration" },
  show_registration = { text = "Print registration marks in the screen corners (manga).", guide = "show_registration" },
  show_toast = { text = "The \"ink loaded\" toast at startup.", guide = "show_toast" },
  tasklist = {
    text = "The names on the bar's tasks and tabs.", guide = "tasklist",
    fields = {
      { "max_chars", type = "whole number", min = 2, text = "Characters an unfocused client's name is cut to, an ellipsis last." },
    },
  },
  terminal = { text = "The terminal vimado starts (`mod+enter`) and runs programs in. Its program's name is the class vimado takes for a terminal.",
    guide = "terminal" },
  terminal_cwd = { text = "A new terminal starts in the focused terminal's working directory, else in `$HOME`.", guide = "terminal_cwd" },
  terminal_names = {
    text = "Name a `terminal` window by the program running in it, read from its title: in the minimap, "
      .. "the bar's tabs and chips, the windows list and unnamed lines.",
    guide = "terminal_names",
  },
  theme = {
    values = "vimado.palette#themes", keys = "vimado.daynight#KEYS", guide = "themes",
    text = "The palette. The id's prefix picks the skin (manga, nahui); a table is a day / night pair.",
    fields = {
      { "day", type = "string", values = "vimado.palette#themes", required = true, text = "The theme by day." },
      { "night", type = "string", values = "vimado.palette#themes", required = true, text = "The theme by night." },
      { "at", type = "table", keys = "vimado.daynight#MODES", unset = "only `Zt` and `bin/vimado-theme` switch",
        text = "When each starts, local time.", fields = {
          { "day", type = "string", required = true, form = "`\"HH:MM\"`", text = "Start of the day theme." },
          { "night", type = "string", required = true, form = "`\"HH:MM\"`", text = "Start of the night theme; not the same time." },
        } },
      { "defer", type = "string|table|false", values = "vimado.daynight#DEFERS", keys = "vimado.daynight#DEFER_KEYS",
        unset = "it switches on time", text = "Hold a scheduled switch: `\"idle\"` until the idle lock. Needs `at`.", fields = {
          { "idle", type = "whole number", min = 1, max = "vimado.daynight#IDLE_MAX", required = true, text = "Seconds without input to wait for." },
        } },
    },
  },
  titlebar = {
    text = "A client's titlebars.", guide = "titlebar",
    fields = {
      { "foot", text = "A second bar under each client with its class, layout and property glyphs." },
      { "props", of = "property ids", items = "vimado.clientprops#ORDER",
        text = "The glyphs that may show, each once; `{}` shows none. They draw in vimado's order." },
    },
  },
  titlebars_on_tiled = {
    text = "`true`: titlebars on tiled clients and the old tasklist. `false`: bar tabs, the focused one the titlebar.",
    guide = "titlebars_on_tiled",
  },
  wallpaper_images = {
    text = "The image of each wallpaper mode: a path, or a table that rotates a directory. `false` drops one.",
    guide = "wallpaper_images", keys = "vimado.settings#IMAGE_MODES",
    fields = {
      image("panel", "The framed image. Relative paths start at the checkout, `~/` at `$HOME`."),
      image("full", "The full-bleed image, as `panel`."),
    },
  },
  wallpaper_ink_print = { text = "Print the image in ink: grayscale and contrast (manga).", guide = "wallpaper_ink_print" },
  wallpaper_mode = {
    values = "vimado.settings#WALL_MODES", guide = "wallpaper_mode",
    text = "`pattern`: paper noise and halftone, no image; `panel`: the image framed on the desk; `full`: the image full bleed.",
  },
  wallpaper_sfx = { text = "The big sound-effect word on the wallpaper (manga). `wallpaper_sfx_jp` holds its kana.", guide = "wallpaper-sfx" },
  wallpaper_sfx_jp = {
    text = "Sound-effect word to kana. Your pairs are added; `false` drops one.", guide = "wallpaper-sfx",
    free = "any word",
  },
  warn_notify_owner = {
    text = "Warn when another daemon owns the notification D-Bus name. `false` for a deliberate dunst or mako setup.",
    guide = "warn_notify_owner",
  },
  wibar = {
    text = "The top bar.", guide = "wibar",
    fields = {
      slot("left", "The left cells in order. Each id once across the three lists."),
      slot("center", "The middle cells; `\"tasks\"` goes only here and takes the free width."),
      slot("right", "The right cells."),
      { "focus_edge", text = "With two or more screens, mark the focused one's bar." },
      { "clock_format", form = "a strftime format, not empty", text = "The manga clock's text after the weekday chip." },
      { "tasklist_min", type = "whole number", min = 0,
        text = "With `titlebars_on_tiled`, hide the tasklist below this many clients; `0` always shows it." },
    },
  },
  zen = {
    text = "Zen mode (`Zz`): the bars hide and each client keeps a slim title strip.", guide = "zen", keys = "vimado.zen#KEYS",
    fields = {
      { "on", text = "Start in zen." },
      { "scope", values = "vimado.zen#SCOPES", text = "One flag for every screen, or one per line." },
      { "titlebar", values = "vimado.zen#TITLEBARS", text = "The strip's side." },
      { "size", type = "whole number", min = "vimado.zen#MIN_SIZE", max = "vimado.zen#MAX_SIZE",
        text = "The strip's height in px, scaled with density and DPI." },
    },
  },
}
