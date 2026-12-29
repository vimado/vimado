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
local termname = require("vimado.termname")
local palettebody = require("vimado.palettebody")
local palettegrid = require("vimado.palettegrid")
local density = require("vimado.density")
local modes = require("vimado.modes")
local skin = require("vimado.skin")
local apps = require("vimado.apps")
local appscan = require("vimado.appscan")
local adrscan = require("vimado.adrscan")
local lineedit = require("vimado.lineedit")
local linenormal = require("vimado.linenormal")
local modal = require("vimado.modal")
local excmd = require("vimado.excmd")
local oskhit = require("vimado.oskhit")

local M = {}
-- how many times the palette opened: an async caller (media `/`) that took
-- it before waiting drops its reply when another open came in between
M.opened = 0
local popup, grabber
-- the pointer grab that closes the palette on a press outside the popup (#763)
local grabbing = false
-- somewm: a transparent wibox per screen instead (a pointer grab there moves the
-- keyboard focus and closes the palette itself)
local scrims = {}
local grab_pointer  -- the outside-press grab (#763, #805), defined with the popup
local leave_normal  -- C-f's normal mode back to editing (below)
local toggle_view  -- a pick list's C-t: list <-> grid (below)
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
  if grabbing then grabbing = false; mousegrabber.stop() end
  for _, sc in ipairs(scrims) do sc.visible = false end
  scrims = {}
  awesome.emit_signal("vimado::palette", false)
  -- the mode palette held the mode's timeout: re-arm it
  if state and state.mode then require("vimado.modes").unhold("palette") end
  state = nil
  if cancel then cancel() end
end

-- the query line, nil while the palette is closed: the specs wait on it after
-- wtype, so a fixed sleep is not needed (#803)
function M.query()
  return state and state.query
end

local function strings() return skin.strings[palette.skin] end

-- the skin's chrome (#483), once per open. manga: an inverted head, the
-- accent `>` block, a 2px frame with a 6px hard shadow. nahui (the Launcher
-- and Palette cards): surface-2 body, surface-3 query, a transparent head, a
-- 2px border-strong frame and no shadow: the card's soft one needs a
-- compositor (docs/ASSETS.md), as the OSD's does. Hairlines are composited
-- over the surface they sit on (palette.over, #481).
local function chrome()
  local r = palette.role
  if palette.skin ~= "nahui" then
    return { shadow = palette.px(6), query_size = "larger", bg = r.bg, query_bg = r.surface_1, foot_bg = r.surface_1,
      row_bg = r.bg, danger_fg = r.row_active_fg }
  end
  local function over(token, ground) return palette.over(palette.theme, token, ground) end
  return { nahui = true, shadow = 0, bg = r.surface_2, query_bg = r.surface_3, foot_bg = r.surface_2,
    row_bg = r.surface_2, frame = over("border_strong", r.surface_2),
    query_rule = over("border_default", r.surface_3), rule = over("border_subtle", r.surface_2),
    count_border = over("border_default", r.surface_3), kbd_border = over("border_default", r.surface_2),
    danger_fg = r.fg_1 }  -- --wm-on-fg
end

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
      local n = termname.client(c, config) -- a terminal's program (#710)
      data.clients[#data.clients + 1] = { name = c.name or "", class = c.class, app = n and n.app,
        label = n and termname.chip(n, c.name), tag = t and t.index, ref = c,
        cut = c.vimado_cut, sticky = c.sticky or nil }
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
  -- the ADRs (#821): git, async and cached. The empty list shows no rows; a scan
  -- that lands with ADRs re-renders once (as appscan does)
  local adrs
  if helping and helping.doc == "adr" then
    adrs = adrscan.get()
    if adrs == nil then
      local mine = state
      adrscan.refresh(function(changed)
        if state == mine and changed then M.render() end
      end)
    end
  end
  -- reg (#596): what the registers hold, by client id
  local regs, reg_clients
  if rowsrc.parse_registers(state.query) then
    regs, reg_clients = require("vimado.modes.operate").registers:list(), {}
    for _, c in ipairs(client.get()) do reg_clients[compat.client_id(c)] = { class = c.class, name = c.name } end
  end
  -- delmarks (#807): the session's marks, only for its queries
  local delm = require("vimado.marks").parse_delmarks(state.query)
  return rowsrc.sections({ windows = data, procs = state.procs, current_tag = cur and (cur.vimado_name or ""),
    current_line = cur and cur.index, lines = #s.tags, user = user, doc_lines = doc and doc.lines,
    docs = cmd and cmd.docs(), read = cmd and cmd.read_doc, adrs = adrs, registers = regs, reg_clients = reg_clients,
    mark_rows = delm and require("vimado.modes.cmd").mark_rows() },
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

-- this user's processes: fn(names, pids by name). In a trial window only its
-- own ones (vimado.freezer.outside), else every one, and no pids: pkill takes them
local function list_procs(user, fn)
  local trial = not require("vimado.idle").may_act(os.getenv)
  awful.spawn.easy_async({ "ps", "-u", user, "-o", trial and "pid=,comm=" or "comm=" }, function(out)
    if not trial then return fn(out) end
    local outside = require("vimado.freezer").outside
    fn(rowsrc.own_procs(out, function(pid) return not outside(pid) end))
  end)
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
    local function none() compat.notify{ title = "pkill", text = T.pal_kill_none:format(op.name) } end
    if not require("vimado.idle").may_act(os.getenv) then
      -- a trial window: pkill would reach the whole machine. Listed again, as
      -- the pids may have changed since the palette opened
      list_procs(os.getenv("USER"), function(_, pids)
        for _, pid in ipairs(pids[op.name] or {}) do awesome.kill(pid, compat.unix_signal("SIGTERM")) end
        if not pids[op.name] then none() end
      end)
      return
    end
    -- pkill exits 1 when nothing matched (the process ended meanwhile)
    awful.spawn.easy_async(op.argv, function(_, _, _, code)
      if code == 1 then none() end
    end)
  elseif op.kind == "rename" then
    local t = aux.primary_tag(s)
    if t then require("vimado.liner").rename(t, op.name) end
  elseif op.kind == "help" then
    require("vimado.modes.cmd").open_doc(op.path, op.heading)
  elseif op.kind == "adr" then
    -- git reads the branch file, vimado/adrscan writes it to a temp; async (#821)
    require("vimado.modes.cmd").open_adr(op)
  elseif op.kind == "line_move" then
    -- :m (#230): an undoable change, like t i
    local undo = require("vimado.liner").move(aux.primary_tag(s), op.to)
    if undo then require("vimado.modes").record_undo(undo) end
  elseif op.kind == "global" then
    -- :g (#231): one undoable change over the matched lines
    local undo = require("vimado.modes.cmd").global(op, s)
    if undo then require("vimado.modes").record_undo(undo) end
  elseif op.kind == "put" then
    -- reg (#596): "{r}p, an undoable change as the key's
    local undo = require("vimado.modes.cmd").operate("put", { where = "after" }, op.register)
    if type(undo) == "function" and config.modal then require("vimado.modes").record_undo(undo) end
  elseif op.kind == "lua" then
    -- after the grabber is gone, so a chunk may grab the keyboard itself
    gears.timer.delayed_call(run_lua, op)
  elseif op.kind == "ai" then
    -- after the grabber is gone: the chat's prompt grabs the keyboard
    gears.timer.delayed_call(function() require("vimado.ai").ask(op.text) end)
  elseif op.kind == "sh" then
    -- :! (#709): detached, its output toasts
    gears.timer.delayed_call(function() require("vimado.exrun").sh(op.line) end)
  elseif op.kind == "term" then
    -- :term (#709): after the grabber is gone, as an insert key's launch
    gears.timer.delayed_call(function() require("vimado.exrun").term(op.line) end)
  elseif op.kind == "delmarks" then
    -- :delmarks (#807): drop the letters (or all), repaint the clients
    require("vimado.modes.cmd").delmarks(op)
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

-- .launcher-head: ink strip, user@host : ~, key hints on the right.
-- nahui's .wm-palette-head: no strip, fg-3 at 11px, the user in the accent.
local function head()
  local user = os.getenv("USER") or "user"
  if state.look.nahui then
    local fg = palette.role.fg_3
    return wibox.widget{
      {
        text(span(ink.current().color, user) .. span(fg, "@" .. (awesome.hostname or "") .. ":~"), palette.fonts.mono_sm),
        nil,
        text(span(fg, "↑↓ · enter · esc"), palette.fonts.mono_sm),
        layout = wibox.layout.align.horizontal,
      },
      left = palette.px(14), right = palette.px(14), top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin,
    }
  end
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
  local caret = on and ink.current().color or state.look.query_bg
  return before .. span(caret, "▌") .. span(palette.role.fg_1, line.text:sub(line.cursor + 1, to))
end

-- the query's size: the launcher_query font, manga's at its mono `larger`
local function query_span(markup)
  local size = state.look.query_size
  return size and ("<span size='" .. size .. "'>" .. markup .. "</span>") or markup
end

local function query_text(on)
  return query_span(query_markup(state.line, on))
end

-- the query's columns: the room the search row leaves it, in mono "0"s of
-- the query's size (measured once per open); -> cols, line height
local function query_cell(ctx, room)
  if not state.query_px then
    local probe = text(query_span(("0"):rep(10)), palette.fonts.launcher_query)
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
      state.search_markup = query_text(state.caret_on)
      state.query_box.markup = state.search_markup
    end }
  end
  state.caret_on = true
  state.blink:again()
end

-- .launcher-search: accent ">" block, the query + caret, the palette's key
-- (mod+: since ADR 0016: : in normal mode; ? scoped to a mode). Built once
-- per open (#578); search_update sets the query box's text.
local function search()
  local scoped = state.mode
  state.search_hint = state.placeholder or (state.rows and skin_t("pal_search"):format(state.title))
    or (scoped and skin_t("pal_hint_mode") or skin_t("pal_hint_all"))
  local key_hint = state.rows and (state.key or "") or (scoped and "?" or "mod+:")
  local look = state.look
  -- the prompt is the skin's signature (Launcher card): manga's accent block
  -- with `>`, nahui's `run »` in the accent, bold, on the query's ground
  local prompt_text = text(span(look.nahui and ink.current().color or palette.role.accent_fg,
    skin_t("launcher_prompt")), palette.fonts.launcher_prompt)
  local prompt = look.nahui
    and wibox.widget{ prompt_text, left = palette.px(16), widget = wibox.container.margin }
    or wibox.widget{
      { prompt_text, left = palette.px(12), right = palette.px(12), widget = wibox.container.margin },
      bg = ink.current().color, widget = wibox.container.background,
    }
  local hint_w
  if look.nahui then
    -- .wm-launcher-count: a 1px box, fg-2 at 11px, 12px off the right edge
    hint_w = key_hint == "" and wibox.widget{ forced_width = palette.px(12), widget = wibox.container.margin }
      or wibox.widget{
        {
          {
            { text(span(palette.role.fg_2, key_hint), palette.fonts.mono_sm),
              left = palette.px(8), right = palette.px(8), top = palette.px(3), bottom = palette.px(3),
              widget = wibox.container.margin },
            shape = gears.shape.rectangle, [compat.BORDER_W] = palette.px(1), [compat.BORDER_C] = look.count_border,
            widget = wibox.container.background,
          },
          valign = "center", widget = wibox.container.place,
        },
        left = palette.px(12), right = palette.px(12), widget = wibox.container.margin,
      }
  else
    hint_w = wibox.widget{ text(span(palette.role.fg_3, key_hint), palette.fonts.mono_sm),
      left = palette.px(12), right = palette.px(12), widget = wibox.container.margin }
  end
  -- the query box gets what the align leaves between the prompt and the hint
  -- (inside the shadow and its own 10px / 12px margins): its columns come from
  -- that, as Clay offers no width to ask at layout time
  local ctx = state.view.ctx
  local fit = function(w) return (compat.fit(ctx, w, math.huge, math.huge)) end
  local gap = look.nahui and palette.px(12) or palette.px(10)
  local cols, line_h = query_cell(ctx,
    popup.width - look.shadow - fit(prompt) - fit(hint_w) - (look.nahui and 2 * (gap + palette.px(2)) or palette.px(20)))
  state.query_cols = cols
  local box = text("", palette.fonts.launcher_query)
  box.forced_height = line_h
  state.search_box = box
  -- nahui's row is at least 42px tall (.wm-launcher-input min-height)
  local pad = palette.px(8)
  if look.nahui then pad = math.max(pad, math.ceil((palette.px(42) - line_h) / 2)) end
  return wibox.widget{
    {
      prompt,
      { box, left = gap, right = gap, top = pad, bottom = pad, widget = wibox.container.margin },
      hint_w,
      layout = wibox.layout.align.horizontal,
    },
    bg = look.query_bg,
    widget = wibox.container.background,
  }
end

local function search_update(query)
  -- an empty query in normal mode still shows its block
  local shown = query ~= "" or state.normal ~= nil
  local markup = query_span(shown and query_markup(state.line, true) or span(state.look.nahui and palette.role.fg_3 or palette.role.fg_4, state.search_hint))
  if state.search_markup ~= markup then
    state.search_box.markup = markup
    state.search_markup = markup
  end
  state.query_box = shown and state.search_box or nil
  if shown then blink() elseif state.blink and state.blink.started then state.blink:stop() end
end

-- the frame's inner width: the popup less the shadow (manga), or less the
-- border (nahui's sits outside its content, manga's paints over it)
local function inner_w()
  return popup.width - state.look.shadow - (state.look.nahui and 2 * palette.px(2) or 0)
end

-- a solid rule across the frame: manga's 1.5px, nahui's 1px hairlines
local function rule(color)
  local line = state.look.nahui and palette.px(1) or 1.5
  return draw.rule{ color = color, line = line, height = line, offset = 1, span = inner_w() }
end

-- The body (#578): section titles (.launcher-section), rows (.launcher-item)
-- and the dashed group breaks, painted on one vimado/draw canvas. A key sets
-- the lines and repaints: no widget per row to build, fit and lay out again.
-- Heights are measured once per open; vimado.palettebody stacks and hits them.
--
-- .launcher-item: glyph, label · hint, keycaps; .is-active inverts,
-- .danger is `danger`, the active danger row fills with it (never the tag ink, #484)
-- a vimado AI row (#31, .ai-row) paints in `ai`, never the accent: its glyph,
-- a wm-ai-badge, and when active ai-surface with an `ai` left rule
-- nahui (Launcher card): the row's own ground, glyphs in the text's colour,
-- the active danger row's text --wm-on-fg, and every active row a 3px
-- accent-press left rule (`ai` on an AI row)
local function row_look(it, active)
  local look = state.look
  local r = palette.role
  local fg = active and (it.danger and look.danger_fg or r.row_active_fg) or (it.danger and r.danger or r.fg_1)
  local o = {
    bg = active and (it.danger and r.danger or r.row_active_bg) or look.row_bg,
    fg = fg,
    glyph = active and fg or (it.danger and r.danger or (look.nahui and fg or ink.current().color)),
    hint = active and fg or r.fg_3,
    edge = active and r.accent_press or nil,
  }
  if it.ai then
    o.bg = active and r.ai_surface or look.row_bg
    o.fg, o.glyph, o.hint = r.fg_1, r.ai, r.fg_3
    o.edge = active and r.ai or nil
  end
  return o
end

local CAPS = 1400  -- ui.caps' letter spacing
local function caps_markup(markup) return "<span letter_spacing='" .. CAPS .. "'>" .. markup .. "</span>" end

-- the line heights, as the per-row widgets measured: a row is its content
-- (label 16px, the glyph, keycaps, the AI badge) in 4px padding, at least
-- hit_min tall (a touch target, #471)
local function body_metrics(ctx)
  local fit_h = function(w) return select(2, compat.fit(ctx, w, math.huge, math.huge)) end
  local k = ui.KBD()
  local caps_h = fit_h(ui.caps(span(palette.role.fg_1, "AI"), palette.fonts.mono_xs))
  -- a glyph's line is its font's: one from a fallback font can be shorter (⌬)
  local glyphs = {}
  local function glyph_h(g)
    glyphs[g] = glyphs[g] or fit_h(text(span(palette.role.fg_1, g)))
    return glyphs[g]
  end
  local m = {
    kbd = k, kbd_h = fit_h(ui.kbd("M")), badge_h = caps_h + palette.px(2), glyph_h = glyph_h,
    title = caps_h + palette.px(8), sep = 7, label_h = palette.px(16), pads = palette.px(8),
    nomatch = fit_h(text(span(palette.role.fg_1, "x"), palette.fonts.mono_sm)),
    caps_h = caps_h, pad = palette.px(12), edge = 0, gap = palette.px(10), glyph_w = palette.px(16),
  }
  -- the grid's cell (#510, the Launcher card): its size is the density's at
  -- the DPI; the glyph twice the row's, the label and the hint one line each
  m.cell, m.grid_pad = palettegrid.cell(palette.metrics.density, palette.dpx), palette.px(16)
  m.cell_font = density.scale_font(palette.fonts.launcher, 2)
  m.cell_glyph_h = palette.skin == "nahui" and palette.px(28)
    or fit_h(text(span(palette.role.fg_1, "◇"), m.cell_font))
  m.sub_h = fit_h(text("x", palette.fonts.launcher_sub))
  if state.look.nahui then
    -- .wm-launcher-row: 8px 16px padding past a 3px left rule, a 14px glyph
    -- slot, 12px gaps, 13px text; .wm-kbd 20px tall; .wm-palette-section
    -- 8px 16px 4px under a 1px rule
    m.kbd_h, m.label_h, m.pads = palette.px(20), fit_h(text("x", palette.fonts.launcher)), palette.px(16)
    m.title, m.sep = caps_h + palette.px(12), palette.px(1)
    m.pad, m.edge, m.gap, m.glyph_w = palette.px(16), palette.px(3), palette.px(12), palette.px(14)
  end
  return m
end

local function line_height(m, l)
  if l.sep then return m.sep end
  if l.group then return m.title end
  if l.nomatch then return m.nomatch end
  if l.cells then return m.cell.h + m.cell.gap end
  local it = l.it
  local content = m.label_h
  if palette.skin == "nahui" and it.icon and not it.ai then content = math.max(content, palette.px(14))
  elseif (it.glyph or "") ~= "" then content = math.max(content, m.glyph_h(it.glyph)) end
  if it.keys and #it.keys > 0 then content = math.max(content, m.kbd_h) end
  if it.ai then content = math.max(content, m.badge_h) end
  return math.max(palette.metrics.hit_min, content + m.pads)
end

-- a keycap's width: manga's cap and its shadow; nahui's .wm-kbd, at least 20px
local function kbd_w(v, ctx, key)
  local k = v.metrics.kbd
  local w = k.left + v.width(v.kbd_label, ctx, key) + k.right
  if state.look.nahui then return math.max(palette.px(20), w) end
  return w + k.shadow
end

-- nahui's .wm-kbd: surface-2 (the active row's: bg), fg-2 (fg-1), a 1px
-- border-default with a 2px bottom, r-1 corners; no shadow
local function paint_kbd_nahui(v, cr, ctx, key, active, x, y, h)
  local m, r = v.metrics, palette.role
  local w, bh, bw = kbd_w(v, ctx, key), m.kbd_h, palette.px(1)
  local by = y + (h - bh) / 2
  local shape = function(c, sw, sh) gears.shape.rounded_rect(c, sw, sh, palette.px(4)) end
  cr:save()
  cr:translate(x, by)
  cr:set_source(gears.color(state.look.kbd_border))
  shape(cr, w, bh)
  cr:fill()
  cr:translate(bw, bw)
  cr:set_source(gears.color(active and r.bg or r.surface_2))
  shape(cr, w - 2 * bw, bh - bw - palette.px(2))
  cr:fill()
  cr:restore()
  cr:set_source(gears.color(active and r.fg_1 or r.fg_2))
  v.kbd_label:draw(cr, ctx, span(active and r.fg_1 or r.fg_2, key), x, by, w, bh - palette.px(1))
  return w
end

-- one keycap (ui.kbd's look, ui.KBD's metrics) at x, centred in the row -> its width
local function paint_kbd(v, cr, ctx, key, active, x, y, h)
  if state.look.nahui then return paint_kbd_nahui(v, cr, ctx, key, active, x, y, h) end
  local k, m = v.metrics.kbd, v.metrics
  local tw = v.width(v.kbd_label, ctx, key)
  local w, bh = k.left + tw + k.right, m.kbd_h - k.shadow
  local by = y + (h - m.kbd_h) / 2
  cr:set_source(gears.color(palette.role.fg_1))
  cr:rectangle(x + k.shadow, by + k.shadow, w, bh)
  cr:fill()
  cr:set_source(gears.color(palette.role.bg))
  cr:rectangle(x, by, w, bh)
  cr:fill()
  cr:set_source(gears.color(palette.role.border_default))
  cr:set_line_width(k.border)
  cr:rectangle(x + k.border / 2, by + k.border / 2, w - k.border, bh - k.border)
  cr:stroke()
  cr:set_source(gears.color(palette.role.fg_1))
  v.kbd_label:draw(cr, ctx, ui.esc(key), x + k.left, by + k.top, tw, k.text_h)
  return w + k.shadow
end

-- the wm-ai-badge at x (.is-active: transparent, in the row's ink) -> its width
local function paint_badge(v, cr, ctx, active, x, y, h)
  local ink_c = active and palette.role.fg_1 or palette.role.ai
  local markup = caps_markup(span(ink_c, "AI"))
  local tw = v.width(v.caps_label, ctx, markup) + 3  -- ui.set_caps' slack
  local w, bh = palette.px(10) + tw, v.metrics.badge_h
  local by = y + (h - bh) / 2
  local shape = gears.shape[palette.skin == "nahui" and "rounded_bar" or "rectangle"]
  local bw = palette.px(1)
  cr:save()
  cr:translate(x, by)
  if not active then
    cr:set_source(gears.color(palette.role.ai_soft))
    shape(cr, w, bh)
    cr:fill()
  end
  cr:translate(bw / 2, bw / 2)
  shape(cr, w - bw, bh - bw)
  cr:set_source(gears.color(active and ink_c or palette.role.ai_border))
  cr:set_line_width(bw)
  cr:stroke()
  cr:restore()
  v.caps_label:draw(cr, ctx, markup, x + palette.px(5), by, tw, bh)
  return w
end

local function paint_row(v, cr, ctx, it, active, w, y, h)
  local look, m = row_look(it, active), v.metrics
  local left = 0
  if m.edge > 0 then
    -- nahui: a 3px left rule on every row, coloured when active
    left = m.edge
    cr:set_source(gears.color(look.edge or look.bg))
    cr:rectangle(0, y, left, h)
    cr:fill()
  elseif it.ai then
    -- 2px past the frame's border, which paints over the rows' first 2px; the
    -- rule takes its width off the row's left padding, so the text doesn't move
    left = palette.px(4)
    cr:set_source(gears.color(active and palette.role.ai or look.bg))
    cr:rectangle(0, y, left, h)
    cr:fill()
  end
  cr:set_source(gears.color(look.bg))
  cr:rectangle(left, y, w - left, h)
  cr:fill()
  -- the glyph slot: nahui draws the row's line pictogram (#487), manga its text glyph
  local gx, gw = m.edge + m.pad, m.glyph_w
  if palette.skin == "nahui" and it.icon and not it.ai then
    local size = palette.px(14)
    local tx, ty, sc = require("vimado.drawgeom").unit_fit(size, size, 24)
    cr:save()
    cr:translate(gx + (gw - size) / 2 + tx, y + (h - size) / 2 + ty)
    cr:scale(sc, sc)
    cr:set_source(gears.color(look.glyph))
    lineicon.paint(cr, it.icon)
    cr:restore()
  elseif (it.glyph or "") ~= "" then
    v.glyph_label:draw(cr, ctx, span(look.glyph, it.glyph), gx, y, gw, h)
  end
  -- keycaps from the right edge, 3px apart
  local x = w - m.pad
  local caps_w = {}
  local keys = it.keys or {}
  if #keys > 0 or it.ai then
    local total = 0
    for i, key in ipairs(keys) do
      caps_w[i] = kbd_w(v, ctx, key)
      total = total + caps_w[i] + (i > 1 and palette.px(3) or 0)
    end
    if it.ai then
      total = total + (#keys > 0 and palette.px(3) or 0)
        + palette.px(10) + v.width(v.caps_label, ctx, caps_markup(span(palette.role.ai, "AI"))) + 3
    end
    x = x - total
    local kx = x
    if it.ai then kx = kx + paint_badge(v, cr, ctx, active, kx, y, h) + palette.px(3) end
    for _, key in ipairs(keys) do kx = kx + paint_kbd(v, cr, ctx, key, active, kx, y, h) + palette.px(3) end
  end
  -- one line, ellipsized, clear of the glyph and the keycaps (manga 10px,
  -- nahui 12px); the hint in its own font where the skin has one (.sub 11px)
  local lx = gx + gw + m.gap
  local hint = it.hint and span(look.hint, " · " .. it.hint)
  if hint and palette.fonts.launcher_sub ~= palette.fonts.launcher then
    hint = "<span font='" .. palette.fonts.launcher_sub .. "'>" .. hint .. "</span>"
  end
  local label = span(look.fg, it.label) .. (hint or "")
  cr:set_source(gears.color(look.fg))
  v.row_label:draw(cr, ctx, label, lx, y + (h - m.label_h) / 2, math.max(0, x - m.gap - lx), m.label_h)
end

-- .wm-launcher-cell: the row's colours over the whole cell, a 3px bottom rule
-- when active (the row's left rule turned), glyph over label over hint, centred
local function paint_cell(v, cr, ctx, it, active, x, y)
  local look, m = row_look(it, active), v.metrics
  local c, rule = m.cell, palette.px(3)
  cr:set_source(gears.color(look.bg))
  cr:rectangle(x, y, c.w, c.h)
  cr:fill()
  if look.edge then
    cr:set_source(gears.color(look.edge))
    cr:rectangle(x, y + c.h - rule, c.w, rule)
    cr:fill()
  end
  local gap, pad = palette.px(4), palette.px(8)
  local hint = (it.hint or "") ~= ""
  local total = m.cell_glyph_h + gap + m.label_h + (hint and m.sub_h or 0)
  local gy = y + math.floor((c.h - rule - total) / 2)
  if palette.skin == "nahui" and it.icon and not it.ai then
    local size = m.cell_glyph_h
    local tx, ty, sc = require("vimado.drawgeom").unit_fit(size, size, 24)
    cr:save()
    cr:translate(x + (c.w - size) / 2 + tx, gy + ty)
    cr:scale(sc, sc)
    cr:set_source(gears.color(look.glyph))
    lineicon.paint(cr, it.icon)
    cr:restore()
  elseif (it.glyph or "") ~= "" then
    v.cell_glyph:draw(cr, ctx, span(look.glyph, it.glyph), x, gy, c.w, m.cell_glyph_h)
  end
  local ly = gy + m.cell_glyph_h + gap
  v.cell_label:draw(cr, ctx, span(look.fg, it.label), x + pad, ly, c.w - 2 * pad, m.label_h)
  if hint then
    v.cell_sub:draw(cr, ctx, span(look.hint, it.hint), x + pad, ly + m.label_h, c.w - 2 * pad, m.sub_h)
  end
end

local function paint_body(v, cr, w, ctx)
  for _, p in ipairs(v.placed) do
    local l, y, h = p.line, p.y, p.h
    if l.sep and v.metrics.edge > 0 then
      -- nahui: the next section's 1px border-top
      cr:set_source(gears.color(state.look.rule))
      cr:rectangle(0, y, w, h)
      cr:fill()
    elseif l.sep then
      -- a dashed 1px rule through the middle of its 7px box
      cr:set_source(gears.color(palette.role.border_subtle))
      cr:set_line_width(1)
      cr:set_dash({ 3, 3 }, 1)
      cr:move_to(0, y + h / 2)
      cr:line_to(w, y + h / 2)
      cr:stroke()
      cr:set_dash({}, 0)
    elseif l.group then
      -- nahui: title and note both fg-3, 8px down, 16px in
      local g, pad = l.group, v.metrics.pad
      local nahui = state.look.nahui
      local ty, th = y, h
      if nahui then ty, th = y + palette.px(8), v.metrics.caps_h end
      local note = caps_markup(span(nahui and palette.role.fg_3 or palette.role.fg_4, (g.note or ""):upper()))
      local note_w = (g.note or "") ~= "" and v.width(v.caps_label, ctx, note) + math.ceil(#g.note * 1.5) or 0
      v.caps_label:draw(cr, ctx, caps_markup(span(palette.role.fg_3, (g.title .. " · " .. #g.items):upper())),
        pad, ty, math.max(0, w - 2 * pad - note_w), th)
      -- as ui.caps pins it: the text at the left of its width + slack
      if note_w > 0 then v.caps_label:draw(cr, ctx, note, w - pad - note_w, ty, note_w, th) end
    elseif l.cells then
      for col, cell in ipairs(l.cells) do
        paint_cell(v, cr, ctx, cell.it, cell.index == state.sel, palettegrid.cell_x(col, v.grid_x, v.metrics.cell), y)
      end
    elseif l.nomatch then
      v.nomatch_label:draw(cr, ctx, span(palette.role.fg_3, skin_t("pal_nomatch"):format(state.query)), 0, y, w, h)
    else
      paint_row(v, cr, ctx, l.it, l.index == state.sel, w, y, h)
    end
  end
end

-- the lines shown for the groups: scroll so the selection stays shown, stack
-- them, repaint (lay out again only when the height changed)
local function body_update(groups)
  local v = state.view
  local lines, sel_line, n
  if state.grid then
    lines, sel_line, n = palettegrid.lines(groups, state.sel, v.grid_cols)
  else
    lines, sel_line, n = palettebody.lines(groups, state.sel)
  end
  v.lines = lines
  local shown = math.min(state.lines or LINES, state.fit or LINES)
  state.top = palettebody.scroll(state.top, sel_line, shown)
  if n == 0 then lines[#lines + 1] = { nomatch = true }; shown = shown + 1 end
  local height
  v.placed, height = palettebody.place(lines, state.top, shown, function(l) return line_height(v.metrics, l) end)
  if v.body_h ~= height then
    v.body_h = height
    v.canvas:relayout()
  else
    v.canvas:redraw()
  end
end

local function body()
  local v = state.view
  v.metrics = body_metrics(v.ctx)
  v.placed, v.body_h = {}, 0
  local label = function(font, align) return draw.label{ font = font, markup = true, align = align or "left" } end
  v.row_label, v.glyph_label = label(palette.fonts.launcher), label(palette.fonts.launcher, "center")
  v.kbd_label = label(v.metrics.kbd.font, "center")
  v.caps_label = label(palette.fonts.mono_xs)
  v.nomatch_label = label(palette.fonts.mono_sm, "center")
  v.cell_glyph, v.cell_label = label(v.metrics.cell_font, "center"), label(palette.fonts.launcher, "center")
  v.cell_sub = label(palette.fonts.launcher_sub, "center")
  v.grid_cols, v.grid_x = palettegrid.fit(inner_w(), v.metrics.grid_pad, v.metrics.cell)
  -- natural widths (keycaps, notes), per open
  local widths = {}
  v.width = function(l, ctx, s)
    widths[l] = widths[l] or {}
    widths[l][s] = widths[l][s] or l:width(ctx, s)
    return widths[l][s]
  end
  v.canvas = draw.canvas{ name = "vimado.cmdpalette.body", span = inner_w(), screen = popup.screen,
    size = function(width) return width, v.body_h end,
    paint = function(_, cr, w, _, ctx) paint_body(v, cr, w, ctx) end }
  -- the row under the pointer: hover selects it, a click runs it
  -- the row under the pointer, or in a grid the cell: { it, index }
  local function under(x, y)
    local p = palettebody.hit(v.placed, y)
    if state.grid then return palettegrid.hit_x(p, x, v.grid_x, v.metrics.cell) end
    return p and p.line.it and p.line
  end
  v.canvas:connect_signal("button::press", function(_, x, y, button)
    local l = button == 1 and under(x, y)
    if l and runnable(l.it) then run(l.it) end
  end)
  popup:connect_signal("mouse::move", function(_, x, y)
    if not state or state.view ~= v then return end
    for _, f in ipairs(popup:find_widgets(x, y)) do
      if f.widget == v.canvas then
        local l = under(x - f.x, y - f.y)
        if l and state.sel ~= l.index then state.sel = l.index; M.render() end
      end
    end
  end)
  return wibox.widget{ v.canvas, top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin }
end

-- .launcher-foot: match count (a pick list: "n / total", the card's
-- wm-launcher-count), launcher hint
-- nahui's .wm-launcher-foot: 8px 16px, fg-2 at 11px, untracked lower case
local function foot()
  local v, nahui = state.view, state.look.nahui
  local font = nahui and palette.fonts.mono_sm or palette.fonts.mono_xs
  v.count = wibox.widget{ font = font, widget = wibox.widget.textbox }
  v.note = wibox.widget{ font = font, widget = wibox.widget.textbox }
  local h, vp = palette.px(nahui and 16 or 10), palette.px(nahui and 8 or 6)
  return wibox.widget{
    {
      { v.count, nil, v.note, layout = wibox.layout.align.horizontal },
      left = h, right = h, top = vp, bottom = vp, widget = wibox.container.margin,
    },
    bg = state.look.foot_bg, widget = wibox.container.background,
  }
end

local function foot_update(count)
  local rows = state.rows
  local n = rows and (count .. " / " .. #rows) or (count .. " MATCHES")
  local right = rows and (state.note or "") or "MOD+R · LAUNCHER"
  if state.look.nahui then
    local fg = palette.role.fg_2
    state.view.count.markup = span(ink.current().color, "●") .. " " .. span(fg, n:lower())
    state.view.note.markup = span(fg, right:lower())
    return
  end
  ui.set_caps(state.view.count, span(ink.current().color, "●") .. " " .. span(palette.role.fg_1, n))
  ui.set_caps(state.view.note, span(palette.role.fg_1, right:upper()))
end

-- the applications section for the query (#248, rowsrc.split_apps); loose
-- matches go in a second group, placed after the commands by render()
local function app_groups(sec, commands)
  if not sec then return {} end
  local items, loose, last = rowsrc.split_apps(sec.items, state.query, commands, TOP_APPS, state.app_last)
  state.app_last = last or state.app_last
  local out = {}
  if #items > 0 then out[1] = { title = sec.title, note = sec.note, items = items } end
  if #loose > 0 then out[#out + 1] = { title = skin_t("pal_more"):format(sec.title), items = loose, loose = true } end
  return out
end

-- a pick list's matches for the query. Ranked once per query (hover and
-- arrows re-render too), and from the last matches when the query only grew:
-- they hold every match of the longer one, which keeps a 30k list typeable.
local function picks()
  local hits, _, last = rowsrc.rank_from(state.last, state.rows, state.query, { counts = state.counts, pos = state.pos })
  state.last = last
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

-- :! / :term's completion sources (#709): the history, and the $PATH names
-- (scanned once per open; the scan landing re-renders)
local function ex_ctx()
  if not state.ex then
    local mine, exrun = state, require("vimado.exrun")
    state.ex = { history = exrun.history() }
    state.ex.names = exrun.names(function(names)
      if state ~= mine then return end
      state.ex.names = names
      if excmd.parse(state.query) then M.render(flat(state.groups or {})[state.sel]) end
    end)
  end
  return state.ex
end

-- the plain palette only: a pick list or a mode's palette keeps its query as text
local function ex_rows()
  if state.rows or state.confirm or state.mode or state.pick then return nil end
  if not (config.palette.shell and excmd.parse(state.query)) then return nil end
  return excmd.rows(state.query, ex_ctx(), strings())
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
  local only = plain and (ex_rows() or config.palette.lua and rowsrc.lua(state.query, strings())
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
  local s = popup.screen
  local width = popup.width
  local wa = s.workarea
  -- the popup's widgets live as long as it does (#578): a render sets text
  -- and colours, never builds the tree again
  local v = state.view
  if not v then
    v = { ctx = { screen = s, dpi = s.dpi } }
    state.view = v
    local look = state.look
    local frame = wibox.widget{
      {
        head(),
        search(),
        rule(look.query_rule or palette.role.border_default),
        body(),
        rule(look.rule or palette.role.border_default),
        foot(),
        layout = wibox.layout.fixed.vertical,
      },
      bg = look.bg, fg = palette.role.fg_1,
      shape = gears.shape.rectangle, [compat.BORDER_W] = not look.nahui and palette.px(2) or nil,
      [compat.BORDER_C] = palette.role.border_default,
      widget = wibox.container.background,
    }
    v.root = look.nahui
      and wibox.widget{ frame, margins = palette.px(2), color = look.frame, widget = wibox.container.margin }
      or ui.hard_shadow(frame, look.shadow)
  end
  search_update(state.query)
  body_update(groups)
  foot_update(count)
  -- the popup is its chrome (head, search, rules, foot: one fit per open)
  -- and the body canvas, whose height palettebody adds up
  if not v.chrome_h then
    v.chrome_h = select(2, compat.fit(v.ctx, v.root, width, math.huge)) - v.body_h
  end
  local height = v.chrome_h + v.body_h
  -- touch rows (hit_min tall, #471) can outgrow the screen: show fewer lines,
  -- so the foot stays on it
  while height > wa.height and (state.fit or LINES) > 1 do
    local step = state.grid and v.metrics.cell.h + v.metrics.cell.gap or palette.metrics.hit_min
    state.fit = math.max(1, (state.fit or LINES) - math.ceil((height - wa.height) / step))
    body_update(groups)
    height = v.chrome_h + v.body_h
  end
  height = math.min(height, wa.height)
  -- centre on the frame, not the frame + shadow; keep the top fixed while
  -- filtering shrinks the list so the search box doesn't jump
  if popup.height ~= height then popup.height = height end
  if not state.y then state.y = wa.y + math.max(0, math.floor((wa.height - height) / 2)) end
  if popup.y ~= state.y then popup.y = state.y end
  if popup.widget ~= v.root then popup.widget = v.root end
  state.groups = groups
end

-- a modifier on its own is not a key: it must not back out of a confirmation
local MODIFIER = { Shift_L = true, Shift_R = true, Control_L = true, Control_R = true, Alt_L = true,
  Alt_R = true, Meta_L = true, Meta_R = true, Super_L = true, Super_R = true, Hyper_L = true,
  Hyper_R = true, Caps_Lock = true, Num_Lock = true, Scroll_Lock = true, Mode_switch = true }

-- the bar's register chip (#596): the palette on `reg`
function M.registers() M.open({ query = "reg " }) end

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
  -- a key the on-screen keyboard typed (external, #805) changes the query: its
  -- grab ended on the press, so arm it again here
  if popup then grab_pointer() end
end

-- Enter on the selection (from the search box or normal mode's Return)
local function accept(shift)
  if state.confirm and not state.armed then return end
  local it = flat(state.groups or {})[state.sel]
  -- a free pick list (#249's dmenu): the typed query, on no match or Shift
  if state.free and (shift or not it) then return run(nil, shift) end
  -- the launcher's unmatched Enter (palette.launcher_run, #709): the typed text
  if state.unmatched and not it and excmd.launcher_line(state.query) then return run(nil, shift) end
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

-- a grid in the query's normal mode: h j k l and the arrows move by cell (a
-- count repeats), unless a command is pending (d h, f l: the query's)
local GRID_KEYS = { h = "left", l = "right", j = "down", k = "up", Left = "left", Right = "right" }
local function grid_normal(ctrl, k)
  local dir = not ctrl and GRID_KEYS[k]
  local st = state.normal
  if not dir or #st.path > 0 then return false end
  for _ = 1, st.count or 1 do state.sel = palettegrid.move(state.view.lines, state.sel, dir) end
  if st.count then
    local fresh = {}
    for key_, val in pairs(st) do fresh[key_] = val end
    fresh.count = nil
    state.normal = fresh
    awesome.emit_signal("vimado::modal", "state", normal_info())
  end
  M.render()
  return true
end

-- the pick list's card for its view: a grid widens it (palettegrid.card_width)
local function card_width(s)
  local wa = s.workarea
  local avail = wa.width - 2 * palette.px(40)
  local extra = state.look.shadow + (state.look.nahui and 2 * palette.px(2) or 0)
  if not state.grid then return math.min(WIDTH + state.look.shadow, avail) end
  local c = palettegrid.cell(palette.metrics.density, palette.dpx)
  return palettegrid.card_width(avail - extra, WIDTH, palette.px(16), c) + extra
end

-- C-t: list <-> grid. The widgets are sized for the card, so they are built
-- again at the new width; the selection stays on its row
function toggle_view()
  state.grid = not state.grid
  state.view, state.fit, state.top = nil, nil, 1
  local wa = popup.screen.workarea
  popup.width = card_width(popup.screen)
  popup.x = wa.x + math.floor((wa.width - popup.width) / 2)
  state.y = nil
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
  -- a pick list's view (#510): C-t toggles; a grid's Up / Down move by row,
  -- C-n / C-p keep the rank order
  if ctrl and k == "t" and state.rows then return toggle_view() end
  if state.grid and (k == "Down" or k == "Up") then
    state.sel = palettegrid.move(state.view.lines, state.sel, k == "Down" and "down" or "up")
    M.render()
    return
  end
  if k == "Down" or (ctrl and k == "n") then state.sel = math.min(count, state.sel + 1); M.render(); return end
  if k == "Up" or (ctrl and k == "p") then state.sel = math.max(1, state.sel - 1); M.render(); return end
  if state.normal and state.grid and grid_normal(ctrl, k) then return end
  if state.normal then return normal_key(mods, k) end
  -- Tab completes an ex command (#709): the selected completion row, else
  -- $PATH / history's common prefix
  if k == "Tab" and not ctrl and ex_rows() then
    local it = flat(state.groups or {})[state.sel]
    local ex = ex_ctx()
    local text = it and it.complete or excmd.complete(state.query, ex.names, ex.history)
    if text then set_line(lineedit.new(text)); M.render() end
    return
  end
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

-- A press outside the popup (desktop, bar, gutter, a client: it is on top of
-- all of them) closes the palette and goes no further, since the pointer is
-- grabbed (#763; the desk menu only closes on a focus change). A grab sees no
-- widget events, so the pointer inside the popup is fed to it by hand: hover
-- selects a row, a click runs it. A press (not a release) closes, and the
-- buttons down when the grab starts are not edges: the click that opened it
-- stays harmless, a second click on the bar's palette button toggles. It
-- ends itself (false) and closes after, never inside its own callback.
-- A press over a shown on-screen keyboard is not outside (#805): vimado's own
-- keyboard is fed here too, its press and release both, so hold-to-repeat and
-- the sticky mods keep working. An external one is an X client a grab cannot
-- forward to, so the grab ends on its press, replays the click with
-- root.fake_input and comes back on the palette's next key (set_line, the
-- keygrabber below).

-- the shown keyboards' screen boxes now (#805): vimado's own (#464) and an
-- external one (#466). vimado/oskhit.over says whether a press is over one.
local function osk_boxes()
  local out = {}
  local bar = require("vimado.oskbar").box()
  if bar then out[#out + 1] = bar end
  local ext = require("vimado.oskext").box()
  if ext then out[#out + 1] = ext end
  return out
end

grab_pointer = function()
  if compat.somewm then return end
  if mousegrabber.isrunning() then return end
  local mine, prev, held = popup, nil, nil
  grabbing = true
  mousegrabber.run(function(m)
    if popup ~= mine then grabbing = false; return false end
    local down = { m.buttons[1], m.buttons[2], m.buttons[3] }
    local edge, upedge
    for i = 1, 3 do
      if down[i] and prev and not prev[i] then edge = edge or i end
      if prev and prev[i] and not down[i] then upedge = upedge or i end
    end
    prev = down
    -- a press fed to vimado's keyboard is released wherever the finger lifts,
    -- the popup included (#805): else the keyboard stays pressed and repeats
    if held and upedge == held then
      local b = held
      held = nil
      gears.timer.delayed_call(function()
        require("vimado.oskbar").forward(false, m.x, m.y, b)
      end)
    end
    local g = popup:geometry()
    local x, y = m.x - g.x, m.y - g.y
    if x >= 0 and y >= 0 and x < g.width and y < g.height then
      if edge == 1 then
        gears.timer.delayed_call(function()
          if popup ~= mine or not state or not state.view then return end
          for _, f in ipairs(popup:find_widgets(x, y)) do
            if f.widget == state.view.canvas then
              f.widget:emit_signal("button::press", x - f.x, y - f.y, 1)
            end
          end
        end)
      elseif not edge and not upedge then
        popup:emit_signal("mouse::move", x, y)
      end
    else
      -- the keyboards are asked only on a press: motion is common, and a held
      -- release is already handled above
      local over
      if edge then over = oskhit.over(osk_boxes(), m.x, m.y) end
      if over and over.kind == "oskbar" then
        -- defer: a forwarded key can close or reopen the palette, never from
        -- inside the grab's own callback (the popup's canvas is fed the same)
        if edge == 1 then
          held = 1
          local sx, sy = m.x, m.y
          gears.timer.delayed_call(function()
            if popup ~= mine then return end
            require("vimado.oskbar").forward(true, sx, sy, 1)
          end)
        end
      elseif over and edge then
        -- end the grab from inside its own callback, then replay (vimado/hold.lua)
        grabbing = false
        local b = edge
        gears.timer.delayed_call(function()
          if popup ~= mine then return end
          root.fake_input("button_press", b)
          root.fake_input("button_release", b)
        end)
        return false
      elseif edge then
        grabbing = false
        gears.timer.delayed_call(function() if popup == mine then M.hide() end end)
        return false
      end
    end
    return true
  end, "left_ptr")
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
-- opts.source: launcher | dmenu | media, the pick list's `palette.view` key (#510).
-- opts.unmatched: Enter with no match calls on_pick(nil, query, alt) (the launcher's
-- `palette.launcher_run`, #709).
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
    sections[#sections + 1] = menus.modes(modal_modes, config.modal and config.modal.key, config.modkey)
  end
  -- the desk menu's layout row shows the live layout, like the mockup
  local lay = awful.layout.get(s)
  for _, it in ipairs(scoped and {} or sections[2].items) do
    if it.action == "layout" then it.glyph, it.hint = layouts.glyph(lay), layouts.label(lay) end
  end
  state = { sections = sections, query = opts.query or "", line = lineedit.new(opts.query), sel = 1, top = 1,
    screen = s, pick = opts.pick, mode = opts.mode, look = chrome() }
  if opts.rows then
    local pos = {}
    for i, r in ipairs(opts.rows) do pos[r] = i end
    state.rows, state.pos, state.counts = opts.rows, pos, opts.counts
    state.on_pick, state.on_cancel = assert(opts.on_pick, "cmdpalette: rows need on_pick"), opts.on_cancel
    state.title, state.placeholder, state.key, state.note = opts.title or "matches", opts.placeholder, opts.key, opts.note
    state.windows, state.free, state.unmatched = opts.windows, opts.free, opts.unmatched
    state.lines = opts.lines and math.max(1, math.min(opts.lines, LINES))
    state.grid = palettegrid.grid(config.palette.view, opts.source)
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
    list_procs(user, function(out)
      if state ~= mine then return end
      state.procs = rowsrc.parse_ps(out)
      -- the rows only show behind `kill ` (#579): typing it renders them
      if rowsrc.wants_procs(state.query) then M.render(flat(state.groups or {})[state.sel]) end
    end)
  end
  local wa = s.workarea
  local width = card_width(s)
  popup = wibox{ screen = s, x = wa.x + math.floor((wa.width - width) / 2), y = wa.y,
    width = width, height = 1, ontop = true, visible = false, type = "dialog",
    bg = "#00000000" }
  M.render()
  -- somewm composites the transparent ground: a click on it closes, and goes
  -- no further. Shown before the popup, so the popup stacks above it
  if compat.somewm then
    for sc in screen do
      local g = sc.geometry
      local wb = wibox{ screen = sc, x = g.x, y = g.y, width = g.width, height = g.height,
        ontop = true, visible = false, type = compat.cover_type(), bg = "#00000000" }
      -- a press over the on-screen keyboard goes to it, not the close (#805):
      -- somewm has no pointer grab, so the scrim would otherwise eat the tap.
      -- `held` is the button fed to the keyboard, released wherever it lifts.
      local held
      local function at(x, y) return oskhit.over(osk_boxes(), g.x + x, g.y + y) end
      wb:connect_signal("button::press", function(_, x, y, button)
        if button > 3 then return end  -- the wheel (4/5) is not a press here
        local o = at(x, y)
        if o and o.kind == "oskbar" then
          if button == 1 then
            held = button
            local sx, sy = g.x + x, g.y + y
            gears.timer.delayed_call(function()
              require("vimado.oskbar").forward(true, sx, sy, 1)
            end)
          end
        else
          M.hide()
        end
      end)
      wb:connect_signal("button::release", function(_, x, y, button)
        if held and button == held then
          held = nil
          local sx, sy = g.x + x, g.y + y
          gears.timer.delayed_call(function()
            require("vimado.oskbar").forward(false, sx, sy, button)
          end)
        end
      end)
      wb.visible = true
      scrims[#scrims + 1] = wb
    end
  end
  popup.visible = true
  awesome.emit_signal("vimado::palette", true)
  grabber = awful.keygrabber.run(function(mods, k, event)
    if not state then return end
    if event == "press" then
      -- an external keyboard's tap ended the grab (#805): arm it again
      grab_pointer()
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
  grab_pointer()
end

-- clicking into a window (focus moves) dismisses it, like the desk menu
client.connect_signal("focus", function() M.hide() end)

return M
