-- vimado/cmdpalette.lua — mod+: command palette (mockup launcher.jsx Palette,
-- styles.css .awm-palette): the launcher's search box, centred, over the
-- apps, the desk menu's commands and every keybinding. Rows: vimado.menus.
local luacompat = require("vimado.luacompat")
local skin_t = require("vimado.skin").t
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local naughty = require("naughty")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local lineicon = require("vimado.lineicon")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local menus = require("vimado.menus")
local layouts = require("vimado.layouts")
local ui = require("vimado.ui")
local aux = require("vimado.aux")
local rowsrc = require("vimado.rowsrc")
local modes = require("vimado.modes")
local skin = require("vimado.skin")
local apps = require("vimado.apps")
local appscan = require("vimado.appscan")
local lineedit = require("vimado.lineedit")
local linenormal = require("vimado.linenormal")
local modal = require("vimado.modal")

local M = {}
-- how many times the palette opened: an async caller (media `/`) that took
-- it before waiting drops its reply when another open came in between
M.opened = 0
local popup, grabber
local leave_normal  -- C-f's normal mode back to editing (below)
local state  -- { sections, query, line (vimado.lineedit), sel, top, procs?, confirm?,
             --   ed? (vimado.linenormal), normal? (its modal state while C-f holds), normal_undo? }

-- px scale with density and DPI: setup() applies both before requiring this
local WIDTH = palette.px(560)
local LINES = 16  -- body rows on screen (.launcher-body max-height 420px)
-- applications shown before a query: the old built-in list's footprint, so
-- the commands below stay on screen; a query searches every app (#248)
local TOP_APPS = 7

local function span(color, text)
  return "<span foreground='" .. color .. "'>" .. ui.esc(text) .. "</span>"
end

local function text(markup, font)
  return wibox.widget{ markup = markup, font = font or palette.fonts.mono, widget = wibox.widget.textbox }
end

local caps = ui.caps

-- Enter arms the kill confirmation 150 ms after its release; any press in
-- between cancels (without detectable auto-repeat X sends a held key as
-- release+press pairs with no gap, so only a real pause arms it)
local function disarm()
  if state and state.arm_timer then state.arm_timer:stop(); state.arm_timer = nil end
  if state then state.armed = false end
end

function M.hide()
  -- a pick list closed without a pick (Escape, a click away, another open)
  local cancel = state and state.rows and not state.picked and state.on_cancel
  disarm()
  -- every close comes through here: no blink timer outlives the palette
  if state and state.blink then
    if state.blink.started then state.blink:stop() end
    state.blink = nil
  end
  if state and state.normal then leave_normal() end
  if grabber then awful.keygrabber.stop(grabber); grabber = nil end
  if popup then popup.visible = false; popup = nil end
  -- the mode palette held the mode's timeout: re-arm it
  if state and state.mode then require("vimado.modes").unhold("palette") end
  state = nil
  if cancel then cancel() end
end

local function strings() return skin.strings[palette.skin] end

-- the query-driven rows (vimado.rowsrc): clients, tags, the process list ps
-- returned at open, the focused tag. Re-read on every render: cheap, and a
-- client that closes while the palette is open drops out.
local function dynamic()
  local user = os.getenv("USER")
  if state.confirm then return rowsrc.confirm(state.confirm, strings(), user) end
  -- the mode palette (#220): the mode's keys alone; a pick list its rows,
  -- plus the windows when it asked for them (the insert keys, #282)
  if state.mode or (state.rows and not state.windows) then return {} end
  local s = state.screen
  local data = { clients = {}, tags = {} }
  for _, c in ipairs(client.get()) do
    if c.valid and not c.skip_taskbar then
      local t = c.first_tag
      data.clients[#data.clients + 1] = { name = c.name or "", class = c.class, tag = t and t.index, ref = c,
        cut = c.vimado_cut }
    end
  end
  if state.rows then return rowsrc.insert_windows(data, state.query, strings(), client.focus) end
  for _, t in ipairs(s.tags) do data.tags[#data.tags + 1] = { name = t.name, index = t.index, ref = t } end
  -- the modal `/` search (#193): the window rows alone
  if state.pick then return rowsrc.clients(data, state.query, strings()) end
  local cur = aux.primary_tag(s)
  -- :g (#231) matches the document's lines: a snapshot only for its queries
  local doc = require("vimado.lines").parse_global(state.query) and require("vimado.modes.cmd").snapshot(s)
  -- the docs: only for a `help` query (seven io.open calls)
  local helping = require("vimado.help").parse(state.query)
  local cmd = helping and require("vimado.modes.cmd")
  return rowsrc.sections({ windows = data, procs = state.procs, current_tag = cur and (cur.vimado_name or ""),
    current_line = cur and cur.index, lines = #s.tags, user = user, doc_lines = doc and doc.lines,
    docs = cmd and cmd.docs(), read = cmd and cmd.read_doc },
    state.query, strings())
end

-- a row runs outside any modal mode: under the mode's grab a launcher_cmd
-- couldn't grab the keyboard (vimado/modes.lua). Escape alone hands back to the mode.
local function hide_for_run()
  M.hide()
  if config.modal then require("vimado.modes").exit() end
end

-- :lua / := (#270; the chunk from rowsrc.lua): the only place vimado runs
-- typed text, here and never through MCP (spec/mcp/palette_lua_spec.lua).
-- Results and errors toast, so they show without the log. A toast holds
-- LUA_LINES lines: `= _G` must not cover the screen.
local LUA_LINES = 30
local function run_lua(op)
  local T = strings()
  local fn, err = load(op.chunk, "=vimado:lua", "t")
  local res = fn and luacompat.pack(pcall(fn))
  if not (res and res[1]) then
    compat.notify{ preset = naughty.config.presets.critical, title = T.pal_lua_error,
      text = gears.string.xml_escape(tostring(err or res[2])) }
    return
  end
  if res.n < 2 and not op.show then return end
  local out = {}
  for i = 2, math.max(res.n, 2) do out[#out + 1] = gears.debug.dump_return(res[i], nil, 1) end
  local lines = gears.string.split(table.concat(out, "\n"), "\n")
  if #lines > LUA_LINES then lines = { luacompat.unpack(lines, 1, LUA_LINES) }; lines[#lines + 1] = "…" end
  compat.notify{ title = T.pal_lua_result, text = gears.string.xml_escape(table.concat(lines, "\n")) }
end

-- a row's `op` (vimado.rowsrc). "ask" keeps the palette open on one danger row;
-- only that row's "kill" signals anything, as an argv (no shell).
local function run_op(op)
  if op.kind == "ask" then
    -- Enter must be released and pressed again to accept (a held key repeats)
    disarm()
    state.confirm, state.sel, state.top = op, 1, 1
    M.render()
    return
  end
  local s = state and state.screen or awful.screen.focused()
  -- a `/` search hands its pick and query back instead of jumping itself
  local pick, query = state and state.pick, state and state.query
  hide_for_run()
  if pick and op.kind == "jump" then
    if op.client.valid then pick(query, op.client) end
  elseif op.kind == "jump" then
    -- like mcp focus_window: unminimizes, views the tag, focuses without warping
    if op.client.valid then op.client:jump_to(false) end
  elseif op.kind == "view" then
    if op.tag.valid then
      op.tag:view_only()
      awful.screen.focus(op.tag.screen)
    end
  elseif op.kind == "kill" then
    local T = strings()
    -- pkill exits 1 when nothing matched (the process ended meanwhile)
    awful.spawn.easy_async(op.argv, function(_, _, _, code)
      if code == 1 then
        compat.notify{ title = "pkill", text = T.pal_kill_none:format(op.name) }
      end
    end)
  elseif op.kind == "rename" then
    local t = aux.primary_tag(s)
    if t then require("vimado.liner").rename(t, op.name) end
  elseif op.kind == "help" then
    require("vimado.modes.cmd").open_doc(op.path, op.heading)
  elseif op.kind == "line_move" then
    -- :m (#230): an undoable change, like t i
    local undo = require("vimado.liner").move(aux.primary_tag(s), op.to)
    if undo then require("vimado.modes").record_undo(undo) end
  elseif op.kind == "global" then
    -- :g (#231): one undoable change over the matched lines
    local undo = require("vimado.modes.cmd").global(op, s)
    if undo then require("vimado.modes").record_undo(undo) end
  elseif op.kind == "lua" then
    -- after the grabber is gone, so a chunk may grab the keyboard itself
    gears.timer.delayed_call(run_lua, op)
  elseif op.kind == "ai" then
    -- after the grabber is gone: the chat's prompt grabs the keyboard
    gears.timer.delayed_call(function() require("vimado.ai").ask(op.text) end)
  end
end

-- hk: a compat.hotkeys() record, c: the client that had focus
local function run_hotkey(hk, c)
  if not (hk and hk.press) then return end
  -- a client binding needs one; vimado's globals of group "client" (mod+tab) don't
  if hk.group == "client" and not hk.vimado_global and not c then return end
  -- after the grabber is gone, so a launcher_cmd that grabs the keyboard
  -- can; global key callbacks ignore the client argument
  gears.timer.delayed_call(hk.press, c)
end

-- deskmenu requires this module, so resolve its actions lazily
-- alt: Shift+Enter, passed to a pick list's on_pick (the launcher: in a terminal)
local function run(it, alt)
  local c = client.focus
  -- a pick list (#248) hands the row back; the caller runs it
  if state and state.rows then
    local on_pick, query = state.on_pick, state.query
    state.picked = true
    hide_for_run()
    return on_pick(it, query, alt or false)
  end
  if it.op then return run_op(it.op) end
  -- a `modes` section row (#507): its key, run once in its mode
  if it.mode then
    hide_for_run()
    gears.timer.delayed_call(function() require("vimado.modes").run_in(it.mode, it.mode_keys) end)
    return
  end
  -- "view tag n": a list of its keys to pick n from (#507)
  if it.each then
    hide_for_run()
    gears.timer.delayed_call(M.open, { rows = it.each, title = it.label, key = "", placeholder = it.label,
      on_pick = function(row) run_hotkey(compat.hotkeys()[row.hotkey], c) end })
    return
  end
  -- a mode palette row (#220): its keys go to the mode, which still holds
  if it.mode_keys then
    local mode = state.mode.mode
    M.hide()
    gears.timer.delayed_call(function() require("vimado.modes").feed(it.mode_keys, mode) end)
    return
  end
  hide_for_run()
  if it.action == "spawn" then
    local spawn = require("vimado.spawn")
    if not it.app then spawn.run(it.arg) return end
    local pid = appscan.launch(it.app)
    if type(pid) ~= "number" then spawn.failed(pid) end
  elseif it.action then
    require("vimado.deskmenu").actions[it.action](it.arg)
  elseif it.hotkey then
    run_hotkey(compat.hotkeys()[it.hotkey], c)
  end
end

local function runnable(it) return (state and state.rows) or it.action or it.hotkey or it.each or it.op
  or it.mode_keys end

local function flat(groups)
  local out = {}
  for _, g in ipairs(groups) do
    for _, it in ipairs(g.items) do out[#out + 1] = it end
  end
  return out
end

-- .launcher-head: ink strip, user@host : ~, key hints on the right
local function head()
  local user = os.getenv("USER") or "user"
  return wibox.widget{
    {
      {
        caps(span(ink.current().color, user:upper())
          .. span(palette.role.fg_4, "@") .. span(palette.role.bg, (awesome.hostname or ""):upper())
          .. "  " .. span(palette.role.fg_4, ":") .. "  " .. span(ink.current().color, "~"),
          palette.fonts.mono_sm),
        nil,
        caps(span(palette.role.fg_4, "↑↓ · ENTER · ESC"), palette.fonts.mono_sm),
        layout = wibox.layout.align.horizontal,
      },
      left = palette.px(12), right = palette.px(12), top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin,
    },
    bg = palette.role.fg_1, widget = wibox.container.background,
  }
end

-- the query with the caret (.wm-cursor: an ink ▌) at the cursor. Off, the
-- glyph stays and takes the box's colour, so the query never shifts.
-- In normal mode (C-f) the caret is a block on the char: ink under it.
-- A query wider than the box scrolls (#279): only the slice lineedit.view
-- keeps around the caret is drawn, once the box knows its columns.
local function query_markup(line, on)
  local normal = state and state.normal
  local from, to = 1, #line.text
  if state and state.query_cols then
    local v = lineedit.view(line, state.query_cols, normal and "block" or "bar", state.query_left)
    from, to, state.query_left = v.from, v.to, v.left
  end
  local before = span(palette.role.fg_1, line.text:sub(from, line.cursor))
  if normal then
    local first = lineedit.chars(line.text:sub(line.cursor + 1))[1]
    local ch = first and first.s or " "
    local block = on and ("<span background='%s' foreground='%s'>%s</span>"):format(ink.current().color,
      palette.role.accent_fg, ui.esc(ch)) or span(palette.role.fg_1, ch)
    return before .. block .. span(palette.role.fg_1, first and line.text:sub(line.cursor + #ch + 1, to) or "")
  end
  local caret = on and ink.current().color or palette.role.surface_1
  return before .. span(caret, "▌") .. span(palette.role.fg_1, line.text:sub(line.cursor + 1, to))
end

local function query_text(on)
  return "<span size='larger'>" .. query_markup(state.line, on) .. "</span>"
end

-- the query's columns: the room the search row leaves it, in mono "0"s of
-- the query's size (measured once per open); -> cols, line height
local function query_cell(ctx, room)
  if not state.query_px then
    local probe = text("<span size='larger'>" .. ("0"):rep(10) .. "</span>")
    local pw, ph = compat.fit(ctx, probe, math.huge, math.huge)
    state.query_px = { pw / 10, ph }
  end
  return math.max(1, math.floor(room / state.query_px[1])), state.query_px[2]
end

-- wm-blink: 1s step-end, half on, half off; a key shows it again (render)
local function blink()
  if not state.blink then
    local mine = state
    state.blink = gears.timer{ timeout = 0.5, autostart = false, callback = function()
      if state ~= mine or not state.query_box then return end
      state.caret_on = not state.caret_on
      state.query_box.markup = query_text(state.caret_on)
    end }
  end
  state.caret_on = true
  state.blink:again()
end

-- .launcher-search: accent ">" block, the query + caret, the palette's key
-- (mod+: since ADR 0016: : in normal mode; ? scoped to a mode)
local function search(query)
  local scoped = state and state.mode
  local hint = state and (state.placeholder or (state.rows and skin_t("pal_search"):format(state.title)))
    or (scoped and skin_t("pal_hint_mode") or skin_t("pal_hint_all"))
  local key_hint = state and state.rows and (state.key or "") or (scoped and "?" or "mod+:")
  -- an empty query in normal mode still shows its block
  local shown = query ~= "" or (state and state.normal ~= nil)
  local prompt = wibox.widget{
    { text(span(palette.role.accent_fg, ">"), palette.fonts.mono),
      left = palette.px(12), right = palette.px(12), widget = wibox.container.margin },
    bg = ink.current().color, widget = wibox.container.background,
  }
  local hint_w = wibox.widget{ text(span(palette.role.fg_3, key_hint), palette.fonts.mono_sm),
    left = palette.px(12), right = palette.px(12), widget = wibox.container.margin }
  -- the query box gets what the align leaves between the prompt and the hint
  -- (inside the 6px shadow and its own 10px margins): its columns come from
  -- that, as Clay offers no width to ask at layout time
  local ctx = { screen = popup.screen, dpi = popup.screen.dpi }
  local fit = function(w) return (compat.fit(ctx, w, math.huge, math.huge)) end
  local cols, line_h = query_cell(ctx,
    popup.width - palette.px(6) - fit(prompt) - fit(hint_w) - palette.px(20))
  state.query_cols = cols
  local body = shown and query_markup(state.line, true) or span(palette.role.fg_4, hint)
  local box = text("<span size='larger'>" .. body .. "</span>")
  box.forced_height = line_h
  if state then
    state.query_box = shown and box or nil
    if shown then blink() elseif state.blink and state.blink.started then state.blink:stop() end
  end
  return wibox.widget{
    {
      prompt,
      { box,
        left = palette.px(10), right = palette.px(10), top = palette.px(8), bottom = palette.px(8), widget = wibox.container.margin },
      hint_w,
      layout = wibox.layout.align.horizontal,
    },
    bg = palette.role.surface_1,
    widget = wibox.container.background,
  }
end

-- a solid 1.5px rule, or a dashed 1px one in a 7px box (the body's group
-- break); as wide as the frame (the popup less the 6px shadow)
local function rule(color, dashed)
  return draw.rule{ color = color, line = dashed and 1 or 1.5, height = dashed and 7 or 1.5,
    dash = dashed and { 3, 3 } or nil, offset = 1, span = popup.width - palette.px(6) }
end

local function title(g)
  local up = function(s) return s:upper() end
  return wibox.widget{
    {
      caps(span(palette.role.fg_3, up(g.title .. " · " .. #g.items)), palette.fonts.mono_xs),
      nil,
      caps(span(palette.role.fg_4, up(g.note or "")), palette.fonts.mono_xs),
      layout = wibox.layout.align.horizontal,
    },
    left = palette.px(12), right = palette.px(12), top = palette.px(4), bottom = palette.px(4), widget = wibox.container.margin,
  }
end

-- .launcher-item: glyph, label · hint, keycaps; .is-active inverts,
-- .danger is `danger`, the active danger row fills with it (never the tag ink, #484)
-- a vimado AI row (#31, .ai-row) paints in `ai`, never the accent: its glyph,
-- a wm-ai-badge, and when active ai-surface with an `ai` left rule
local function ai_badge(active)
  -- the active row's badge is transparent, in the row's ink (.is-active .wm-ai-badge)
  local ink = active and palette.role.fg_1 or palette.role.ai
  return wibox.widget{
    { caps(span(ink, "AI"), palette.fonts.mono_xs),
      left = palette.px(5), right = palette.px(5), top = palette.px(1), bottom = palette.px(1),
      widget = wibox.container.margin },
    -- .wm-ai-badge: ai-soft fill, ai text, 1px ai-border outline, the skin's chip radius
    bg = not active and palette.role.ai_soft or nil, shape = gears.shape[palette.skin == "nahui" and "rounded_bar" or "rectangle"],
    shape_border_width = palette.px(1), shape_border_color = active and ink or palette.role.ai_border,
    widget = wibox.container.background,
  }
end

-- the glyph slot: nahui draws the row's line pictogram (#487), manga its text glyph
local function glyph_slot(it, color)
  if palette.skin == "nahui" and it.icon and not it.ai then
    return lineicon.new(it.icon, color, palette.px(14))
  end
  return text(span(color, it.glyph or ""))
end

local function item(it, active, index)
  local accent = ink.current().color
  local bg = active and (it.danger and palette.role.danger or palette.role.row_active_bg) or palette.role.bg
  local fg = active and palette.role.row_active_fg or (it.danger and palette.role.danger or palette.role.fg_1)
  local glyph_c = active and palette.role.row_active_fg or (it.danger and palette.role.danger or accent)
  local hint_c = active and palette.role.row_active_fg or palette.role.fg_3
  if it.ai then
    bg = active and palette.role.ai_surface or palette.role.bg
    fg, glyph_c, hint_c = palette.role.fg_1, palette.role.ai, palette.role.fg_3
  end
  local keys = wibox.widget{ spacing = palette.px(3), layout = wibox.layout.fixed.horizontal }
  if it.ai then keys:add(ai_badge(active)) end
  for _, k in ipairs(it.keys or {}) do keys:add(ui.kbd(k)) end
  local label = span(fg, it.label) .. (it.hint and span(hint_c, " · " .. it.hint) or "")
  local w = wibox.widget{
    {
      {
        {
          { glyph_slot(it, glyph_c), forced_width = palette.px(16), widget = wibox.container.place },
          {
            -- one line, ellipsized: align lays it out full height, place keeps it
            { { markup = label, font = palette.fonts.mono, ellipsize = "end", wrap = "char",
                forced_height = palette.px(16), widget = wibox.widget.textbox },
              valign = "center", halign = "left", widget = wibox.container.place },
            left = palette.px(10), right = palette.px(10), widget = wibox.container.margin,
          },
          { keys, valign = "center", widget = wibox.container.place },
          layout = wibox.layout.align.horizontal,
        },
        left = palette.px(12), right = palette.px(12), top = palette.px(4), bottom = palette.px(4), widget = wibox.container.margin,
      },
      -- a touch target (#471)
      strategy = "min", height = palette.metrics.hit_min, widget = wibox.container.constraint,
    },
    bg = bg, widget = wibox.container.background,
  }
  if it.ai then
    -- 2px past the frame's border, which paints over the rows' first 2px; the
    -- rule takes its width off the row's left padding, so the text doesn't move
    w.widget.widget.left = palette.px(8)
    w = wibox.widget{ w, left = palette.px(4), color = active and palette.role.ai or bg, widget = wibox.container.margin }
  end
  w:connect_signal("mouse::enter", function()
    if state and state.sel ~= index then state.sel = index; M.render() end
  end)
  w:buttons(gears.table.join(awful.button({}, 1, function()
    if runnable(it) then run(it) end
  end)))
  return w
end

-- body lines: section titles and rows; scroll so the selection stays shown
local function body(groups)
  local lines, sel_line, n = {}, 1, 0
  for gi, g in ipairs(groups) do
    if gi > 1 then lines[#lines + 1] = { sep = true } end
    lines[#lines + 1] = { group = g }
    for _, it in ipairs(g.items) do
      n = n + 1
      lines[#lines + 1] = { it = it, index = n }
      if n == state.sel then sel_line = #lines end
    end
  end
  local shown = math.min(state.lines or LINES, state.fit or LINES)
  if sel_line < state.top then state.top = math.max(1, sel_line - 1) end
  if sel_line >= state.top + shown then state.top = sel_line - shown + 1 end
  local list = wibox.widget{ layout = wibox.layout.fixed.vertical }
  for i = state.top, math.min(#lines, state.top + shown - 1) do
    local l = lines[i]
    if l.sep then list:add(rule(palette.role.border_subtle, true))
    elseif l.group then list:add(title(l.group))
    else list:add(item(l.it, l.index == state.sel, l.index)) end
  end
  if n == 0 then
    list:add(wibox.widget{
      text(span(palette.role.fg_3, skin_t("pal_nomatch"):format(state.query)),
        palette.fonts.mono_sm),
      halign = "center", widget = wibox.container.place,
    })
  end
  return wibox.widget{ list, top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin }
end

-- .launcher-foot: match count (a pick list: "n / total", the card's
-- wm-launcher-count), launcher hint
local function foot(count)
  local rows = state.rows
  local n = rows and (count .. " / " .. #rows) or (count .. " MATCHES")
  local right = rows and (state.note or "") or "MOD+R · LAUNCHER"
  return wibox.widget{
    {
      {
        caps(span(ink.current().color, "●") .. " " .. span(palette.role.fg_1, n), palette.fonts.mono_xs),
        nil,
        caps(span(palette.role.fg_1, right:upper()), palette.fonts.mono_xs),
        layout = wibox.layout.align.horizontal,
      },
      left = palette.px(10), right = palette.px(10), top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin,
    },
    bg = palette.role.surface_1, widget = wibox.container.background,
  }
end

-- the applications section for the query (#248, rowsrc.split_apps); loose
-- matches go in a second group, placed after the commands by render()
local function app_groups(sec, commands)
  if not sec then return {} end
  local items, loose = rowsrc.split_apps(sec.items, state.query, commands, TOP_APPS)
  local out = {}
  if #items > 0 then out[1] = { title = sec.title, note = sec.note, items = items } end
  if #loose > 0 then out[#out + 1] = { title = skin_t("pal_more"):format(sec.title), items = loose, loose = true } end
  return out
end

-- a pick list's matches for the query. Ranked once per query (hover and
-- arrows re-render too), and from the last matches when the query only grew:
-- they hold every match of the longer one, which keeps a 30k list typeable.
local function picks()
  local q, last = state.query, state.last
  if last and last.q == q then return last.hits end
  local pool = (last and rowsrc.extends(last.q, q)) and last.hits or state.rows
  local hits = rowsrc.rank(pool, q, { counts = state.counts, pos = state.pos })
  state.last = { q = q, hits = hits }
  return hits
end

-- swap a pick list's rows while it is open (the launcher's scan landing);
-- false when no pick list is up. The selection stays on the same label.
function M.set_rows(rows)
  if not (state and state.rows) then return false end
  local keep = flat(state.groups or {})[state.sel]
  local pos = {}
  for i, r in ipairs(rows) do pos[r] = i end
  state.rows, state.pos, state.last = rows, pos, nil
  M.render(keep)
  return true
end

-- the cursor line's name, "" when unnamed
local function line_name()
  local t = aux.primary_tag(state.screen)
  return t and t.vimado_name or ""
end

-- `keep`: an item to stay selected across the rebuild (rowsrc.find_row), for a
-- re-render the user didn't cause
function M.render(keep)
  if not (state and popup) then return end
  -- the dynamic rows follow the static ones, so the first row stays harmless
  local groups = {}
  -- :lua / := (#270) and ask / ai (#31, with vimado AI on): one row instead of
  -- every other row, in the plain palette only (a pick list or a mode's
  -- palette keeps its query as text)
  local plain = not (state.rows or state.confirm or state.mode or state.pick)
  local only = plain and (config.palette.lua and rowsrc.lua(state.query, strings())
    or config.ai and rowsrc.ai(state.query, strings()))
  if only then
    groups = only
  elseif state.rows then
    local items = picks()
    if #items > 0 then groups[1] = { title = state.title, items = items } end
  elseif not state.confirm and not (plain and rowsrc.explicit(state.query, line_name())) then
    local secs = state.sections
    local app_sec = secs[1] and secs[1].title == "applications" and secs[1] or nil
    if app_sec then secs = { luacompat.unpack(secs, 2) } end
    local commands = menus.filter(secs, state.query)
    for _, g in ipairs(app_groups(app_sec, #commands > 0)) do groups[#groups + 1] = g end
    -- loose app matches come after the commands (app_groups marks them)
    local loose = groups[#groups] and groups[#groups].loose and table.remove(groups)
    for _, g in ipairs(commands) do groups[#groups + 1] = g end
    if loose then groups[#groups + 1] = loose end
  end
  if not only then
    for _, g in ipairs(dynamic()) do groups[#groups + 1] = g end
  end
  local all = flat(groups)
  local count = #all
  if keep then
    state.sel = rowsrc.find_row(all, keep) or state.sel
  end
  state.sel = math.max(1, math.min(state.sel, count))
  local function build()
    local frame = wibox.widget{
      {
        head(),
        search(state.query),
        rule(palette.role.border_default),
        body(groups),
        rule(palette.role.border_default),
        foot(count),
        layout = wibox.layout.fixed.vertical,
      },
      bg = palette.role.bg, fg = palette.role.fg_1,
      shape = gears.shape.rectangle, shape_border_width = palette.px(2), shape_border_color = palette.role.border_default,
      widget = wibox.container.background,
    }
    return ui.hard_shadow(frame, palette.px(6))
  end
  local s = popup.screen
  local width = popup.width
  local wa = s.workarea
  local ctx = { screen = s, dpi = s.dpi }
  local w = build()
  local _, height = compat.fit(ctx, w, width, math.huge)
  -- touch rows (hit_min tall, #471) can outgrow the screen: show fewer lines,
  -- so the foot stays on it
  while height > wa.height and (state.fit or LINES) > 1 do
    state.fit = math.max(1, (state.fit or LINES) - math.ceil((height - wa.height) / palette.metrics.hit_min))
    w = build()
    _, height = compat.fit(ctx, w, width, math.huge)
  end
  height = math.min(height, wa.height)
  -- centre on the frame, not the frame + shadow; keep the top fixed while
  -- filtering shrinks the list so the search box doesn't jump
  popup.height = height
  if not state.y then state.y = wa.y + math.max(0, math.floor((wa.height - height) / 2)) end
  popup.y = state.y
  popup.widget = w
  state.groups = groups
end

-- a modifier on its own is not a key: it must not back out of a confirmation
local MODIFIER = { Shift_L = true, Shift_R = true, Control_L = true, Control_R = true, Alt_L = true,
  Alt_R = true, Meta_L = true, Meta_R = true, Super_L = true, Super_R = true, Hyper_L = true,
  Hyper_R = true, Caps_Lock = true, Num_Lock = true, Scroll_Lock = true, Mode_switch = true }

-- C-r {reg}: the titles of the clients that register holds (registers hold
-- clients, vimado.registers), joined by spaces as vim joins a register's lines;
-- a text register (the query's own yank, #251) its text
local function registers() return require("vimado.modes.operate").registers end
local function register_text(name)
  local e = registers():get(name)
  if e and e.text then return e.text end
  local by, names = {}, {}
  for _, c in ipairs(client.get()) do by[compat.client_id(c)] = c end
  for _, id in ipairs(e and e.ids or {}) do
    if by[id] and by[id].name then names[#names + 1] = by[id].name end
  end
  return table.concat(names, " ")
end

local function set_line(line)
  if line.text ~= state.query then state.sel, state.top = 1, 1 end
  state.line, state.query = line, line.text
end

-- Enter on the selection (from the search box or normal mode's Return)
local function accept(shift)
  if state.confirm and not state.armed then return end
  local it = flat(state.groups or {})[state.sel]
  -- a free pick list (#249's dmenu): the typed query, on no match or Shift
  if state.free and (shift or not it) then return run(nil, shift) end
  if it and runnable(it) then run(it, shift) end
end

-- the query's normal mode (C-f, #251) on vimado::modal as a mode of its own, so
-- the chip and the keyhint show it. It runs on the palette's grabber, not
-- vimado.modes: a mode under the palette (`:` from normal mode) keeps running.
local function normal_info()
  local st = state.normal
  return { mode = linenormal.MODE, mode_label = st.stack[1].label, label = st.label, pending = modal.pending(st),
           count = st.count, keys = { luacompat.unpack(st.path) }, table = st.table, once = false }
end

-- back to editing; the chip shows the mode under the palette again, if any
function leave_normal()
  if not (state and state.normal) then return end
  state.normal_undo, state.normal = state.normal.undo, nil
  awesome.emit_signal("vimado::modal", "exit", { mode = linenormal.MODE })
  local under = modes.info()
  if under then awesome.emit_signal("vimado::modal", "state", under) end
end

local function enter_normal(line)
  state.ed = state.ed or linenormal.new({
    get = function() return state.line end,
    set = set_line,
    insert = function(l) leave_normal(); set_line(l) end,
    accept = function() accept(false) end,
    cancel = function() M.hide() end,
    yank = function(text, op) registers():store({ op = op, text = text }, op == "cut" and "-" or nil) end,
    put = function() return register_text('"') end,
  })
  local undo
  line, undo = state.ed.enter(line)
  set_line(line)
  state.normal = modal.record(modal.start(state.ed.keytable, { name = linenormal.MODE, undo = state.normal_undo }),
    undo)
  awesome.emit_signal("vimado::modal", "enter", normal_info())
end

-- an action's undo; it may have left normal mode (c, i): then the stack kept
-- for the next C-f takes it
local function record(undo)
  if state.normal then state.normal = modal.record(state.normal, undo); return end
  state.normal_undo = modal.record({ undo = state.normal_undo or {} }, undo).undo
end

local function normal_key(mods, k)
  local mine = state
  local acts
  state.normal, acts = modal.feed(state.normal, mods, k, "press")
  for _, a in ipairs(acts) do
    if state ~= mine or not state.normal then break end
    if a.kind == "run" then
      local ok, ret = xpcall(a.fn, debug.traceback, a.ctx)
      if not ok then gears.debug.print_warning("vimado: cmdpalette: " .. tostring(ret)) end
      if ok and state == mine then record(ret) end
    elseif a.kind == "undo" then
      a.fn()
    else
      leave_normal()
    end
  end
  if state ~= mine then return end
  if state.normal then awesome.emit_signal("vimado::modal", "state", normal_info()) end
  M.render()
end

local function key(mods, k)
  if MODIFIER[k] or k:find("^ISO_") then return end
  local ctrl, shift = false, false
  for _, m in ipairs(mods) do
    if m == "Control" then ctrl = true elseif m == "Shift" then shift = true end
  end
  local count = #flat(state.groups or {})
  local enter = lineedit.accepts(mods, k)
  if state.confirm and not enter then
    -- anything but Enter backs out of the kill confirmation first
    disarm()
    state.confirm, state.sel, state.top = nil, 1, 1
    if k == "Escape" or (ctrl and (k == "g" or k == "c")) then M.render(); return end
  end
  if k == "Down" or (ctrl and k == "n") then state.sel = math.min(count, state.sel + 1); M.render(); return end
  if k == "Up" or (ctrl and k == "p") then state.sel = math.max(1, state.sel - 1); M.render(); return end
  if state.normal then return normal_key(mods, k) end
  local line, act = lineedit.feed(state.line, mods, k)
  if act == "cancel" then M.hide(); return end
  if act == "accept" then return accept(shift) end
  if act == "pass" then return end
  if act == "normal" then enter_normal(line); M.render(); return end
  if act == "primary" then
    local sel = rawget(_G, "selection")
    line = lineedit.insert(line, sel and sel() or "")
  elseif type(act) == "table" then
    line = lineedit.insert(line, register_text(act.register))
  end
  set_line(line)
  M.render()
end

-- opts.pick(query, client) scopes it to the windows and returns the choice
-- to the caller (normal mode's `/`, #193); no static rows, no process list.
-- opts.mode (vimado.modes.info(), #220: ? in a mode) scopes it to that mode's
-- keys, as runnable rows; Escape hands back to the mode.
-- opts.query: the query it opens with (t c: "rename ", #219)
-- opts.rows: a pick list (#248; media `/`, the launcher, #249's dmenu): those
-- rows alone ({ label, hint?, glyph?, app? }), ranked by rowsrc.rank (with
-- opts.counts, by label). Enter calls opts.on_pick(row, query, alt), alt
-- true for Shift+Enter; closing
-- without a pick calls opts.on_cancel(). opts.free: Enter with no match, or
-- Shift+Enter, calls on_pick(nil, query, alt) (dmenu, #249). opts.lines: body
-- rows shown, at most the palette's own. opts.title (the section),
-- opts.placeholder, opts.key (the search box's right hint), opts.note (foot).
-- opts.windows: the window rows follow the matches once a query is typed
-- (rowsrc.insert_windows, #282); on_pick gets them too (row.op.kind "place").
function M.open(opts)
  M.opened = M.opened + 1
  M.hide()
  opts = opts or {}
  local s = awful.screen.focused()
  local scoped = opts.pick or opts.mode or opts.rows
  local function app_rows() return apps.rows(appscan.get(), skin.traits[palette.skin].app_hint, appscan.counts()) end
  local sections = scoped and {} or menus.palette(config, compat.hotkeys(), config.modkey, app_rows(),
    os.getenv("VIMADO_TUTOR") ~= nil)
  if opts.mode then sections[1] = menus.mode_rows(opts.mode) end
  -- the modal layer's keys, as reference rows (#162); none without config.modal.
  -- A preset query (t c) leaves them out: its key's own row would match first
  local modal_modes = (scoped or opts.query) and {} or modes.modes()
  if #modal_modes > 0 then
    sections[#sections + 1] = menus.modes(modal_modes, config.modal and config.modal.key)
  end
  -- the desk menu's layout row shows the live layout, like the mockup
  local lay = awful.layout.get(s)
  for _, it in ipairs(scoped and {} or sections[2].items) do
    if it.action == "layout" then it.glyph, it.hint = layouts.glyph(lay), layouts.label(lay) end
  end
  state = { sections = sections, query = opts.query or "", line = lineedit.new(opts.query), sel = 1, top = 1,
    screen = s, pick = opts.pick, mode = opts.mode }
  if opts.rows then
    local pos = {}
    for i, r in ipairs(opts.rows) do pos[r] = i end
    state.rows, state.pos, state.counts = opts.rows, pos, opts.counts
    state.on_pick, state.on_cancel = assert(opts.on_pick, "cmdpalette: rows need on_pick"), opts.on_cancel
    state.title, state.placeholder, state.key, state.note = opts.title or "matches", opts.placeholder, opts.key, opts.note
    state.windows, state.free = opts.windows, opts.free
    state.lines = opts.lines and math.max(1, math.min(opts.lines, LINES))
  end
  -- a once-run's timeout must not end the mode while its palette is up
  if opts.mode then modes.hold("palette") end
  -- argv, no shell. The list lands after the palette opens; a stale reply
  -- (palette closed or reopened) is dropped.
  -- ps lists this user's processes only, matching pkill -u: the counts are killable ones
  local mine, user = state, os.getenv("USER")
  -- the cached apps show at once; a rescan that changed them swaps them in
  if not scoped then
    appscan.refresh(function(changed)
      if state ~= mine or not changed then return end
      local rows = app_rows()
      if #rows > 0 then state.sections[1] = menus.palette(config, {}, config.modkey, rows)[1] end
      M.render(flat(state.groups or {})[state.sel])
    end)
  end
  if user and user ~= "" and not scoped then
    awful.spawn.easy_async({ "ps", "-u", user, "-o", "comm=" }, function(out)
      if state ~= mine then return end
      state.procs = rowsrc.parse_ps(out)
      -- the rows only show behind `kill ` (#579): typing it renders them
      if rowsrc.wants_procs(state.query) then M.render(flat(state.groups or {})[state.sel]) end
    end)
  end
  local wa = s.workarea
  local width = math.min(WIDTH + palette.px(6), wa.width - 2 * palette.px(40))
  popup = wibox{ screen = s, x = wa.x + math.floor((wa.width - width) / 2), y = wa.y,
    width = width, height = 1, ontop = true, visible = false, type = "dialog",
    bg = "#00000000" }
  M.render()
  popup.visible = true
  grabber = awful.keygrabber.run(function(mods, k, event)
    if not state then return end
    if event == "press" then
      -- a press cancels a pending arm; key() then sees an unarmed confirm
      if state.arm_timer then state.arm_timer:stop(); state.arm_timer = nil end
      key(mods, k)
    elseif event == "release" and state.confirm and lineedit.accepts(mods, k) then
      if state.arm_timer then state.arm_timer:stop() end
      local mine = state
      state.arm_timer = gears.timer.start_new(0.15, function()
        if state == mine and state.confirm then state.armed = true end
        if state == mine then state.arm_timer = nil end
        return false
      end)
    end
  end)
end

-- clicking into a window (focus moves) dismisses it, like the desk menu
client.connect_signal("focus", function() M.hide() end)

return M
