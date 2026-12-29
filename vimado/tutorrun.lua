-- vimado/tutorrun.lua — runs a vimado tutor lesson (#271, ADR 0018) in the
-- nested vimado bin/vimado-tutor starts: builds the lesson's lines of xterm
-- words, rechecks the step's goal after every key, line and window change,
-- and draws the panel, a wibox (never a client, so never a word). Runtime;
-- vimado/init.lua requires it only when VIMADO_TUTOR is set. vimado/tutor.lua holds
-- the lessons and the checks.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local tutor = require("vimado.tutor")
local compat = require("vimado.compat")

local M = {}

-- a lesson that hasn't mapped all its words by then starts anyway (toast)
local SETUP_TIMEOUT = 10

local s, lesson, index, panel, text
local state = "setup"  -- setup | step | done
-- the X display Xephyr's window is on (bin/test-xephyr.sh); nil: no host. A held
-- step shows once a key arrives (heard), for a host where the grab can't be had;
-- once the grab was held, every release holds the step back again
local host = os.getenv("VIMADO_XEPHYR_HOST")
local grab, heard, held = nil, false, false
local step_i, keys, echo, start_view, hint, scores = 1, 0, {}, nil, nil, {}

-- VIMADO_TUTOR_FIGLET=0 draws the words in the large font even with figlet
local function has_figlet()
  if os.getenv("VIMADO_TUTOR_FIGLET") == "0" then return false end
  for dir in (os.getenv("PATH") or ""):gmatch("[^:]+") do
    local f = io.open(dir .. "/figlet", "r")
    if f then f:close(); return true end
  end
  return false
end

-- progress on stderr (awesome's log): make test-integration-tutor waits on it
local function log(msg) io.stderr:write("vimado: tutor: ", lesson.id, " ", msg, "\n") end

-- the client state goals may test (tutor.view props), by window id
local function props(by_id)
  local out = {}
  for id, c in pairs(by_id) do
    if c.valid then
      out[id] = { floating = c.floating, maximized = c.maximized, fullscreen = c.fullscreen,
                  ontop = c.ontop, mark = c.vimado_mark }
    end
  end
  return out
end

local function view()
  local doc, cur, by_id = require("vimado.modes.cmd").snapshot(s)
  return tutor.view(doc, cur, props(by_id))
end

-- `keys` in the lesson text show in the accent
local function rich(str)
  local accent = ink.current().color
  return (ui.esc(str):gsub("`([^`]+)`", function(k)
    return "<span foreground='" .. accent .. "'><b>" .. k .. "</b></span>"
  end))
end
local function dim(str)
  local col = palette.skin == "nahui" and palette.role.fg_2 or palette.ink_4
  return "<span foreground='" .. col .. "'>" .. ui.esc(str) .. "</span>"
end

local function body()
  local out, strings = {}, require("vimado.skin").strings[palette.skin]
  local ask, hold = false, false
  if host then ask, hold = tutor.gate(grab, heard, held) end
  if ask then
    out[1] = "<b>" .. rich(strings.tutor_grab) .. "</b>"
    out[2] = ""
  end
  -- a held step has one key to press, ctrl+shift; the scores of a finished lesson stay
  hold = hold and state ~= "done"
  local info = require("vimado.modes").info()
  local mode_first = not hold
    and tutor.mode_first(lesson, state, info and info.mode, require("vimado.cmdpalette").query() ~= nil)
  if mode_first then
    out[#out + 1] = "<b>" .. rich(strings.tutor_mode) .. "</b>"
    out[#out + 1] = ""
  end
  out[#out + 1] = "<b>" .. ui.esc("vimado tutor · " .. lesson.title) .. "</b>"
  if hold then return table.concat(out, "\n") end
  if state == "setup" then
    out[#out + 1] = dim("opening the lesson's windows...")
  elseif state == "step" then
    local st = lesson.steps[step_i]
    out[#out + 1] = dim(("step %d / %d"):format(step_i, #lesson.steps))
    out[#out + 1] = ""
    out[#out + 1] = rich(st.text)
    out[#out + 1] = ""
    out[#out + 1] = dim("keys ") .. ui.esc(table.concat(echo, " ")) .. "  "
      .. dim(("%d / par %d"):format(keys, st.par))
    local h = hint or tutor.hint(st, keys)
    if h then out[#out + 1] = rich("hint: " .. h) end
  else
    local total, par = 0, 0
    for i, sc in ipairs(scores) do
      out[#out + 1] = dim(("step %d  "):format(i)) .. ui.esc(sc.text)
      total, par = total + sc.keys, par + sc.par
    end
    out[#out + 1] = ""
    out[#out + 1] = "<b>" .. ui.esc("lesson " .. tutor.score(total, par)) .. "</b>"
    local nxt = tutor.LESSONS[index + 1]
    out[#out + 1] = dim(nxt and ("next lesson: " .. nxt.id) or "that was the last lesson")
  end
  if not mode_first then
    out[#out + 1] = ""
    out[#out + 1] = dim("mod+; enters normal mode, Escape leaves it")
  end
  return table.concat(out, "\n")
end

local function draw()
  if not panel then return end
  text.markup = body()
  local gap = palette.metrics.gap_outer
  local w = palette.px(440)
  local pad = palette.px(14)
  local h = text:get_height_for_width(w - 2 * pad, s) + 2 * palette.px(10)
  local wa = s.workarea
  panel:geometry({ x = wa.x + wa.width - w - gap, y = wa.y + gap, width = w, height = h })
  panel.visible = true
end

-- manga: the ink block of its hint strip. nahui: raised as its toasts are, so
-- the accent keys read on it
local function make_panel()
  local nahui, role = palette.skin == "nahui", palette.role
  text = wibox.widget{ font = palette.fonts.mono, wrap = "word_char", widget = wibox.widget.textbox }
  panel = wibox{
    screen = s, visible = false, ontop = true, type = "dock", input_passthrough = true,
    bg = nahui and role.surface_4 or palette.ink, fg = nahui and role.fg_1 or palette.paper,
    border_width = nahui and palette.dpx(1) or 0, border_color = nahui and role.border_raised or nil,
    widget = wibox.widget{ text, left = palette.px(14), right = palette.px(14), top = palette.px(10),
                           bottom = palette.px(10), widget = wibox.container.margin },
  }
end

-- follow the grab in the title of Xephyr's window on the host. Without xprop
-- the panel can't tell, so it keeps asking and holds nothing back
local function watch_grab()
  local pid
  local function watch(verb, other)
    local name = ("Xephyr on %s.0 (ctrl+shift %s mouse and keyboard)"):format(os.getenv("DISPLAY"), verb)
    pid = awful.spawn.with_line_callback({ "xprop", "-display", host, "-name", name, "-spy", "WM_NAME" }, {
      stdout = function(line)
        local g = tutor.grabbed(line)
        if g == nil or g == grab then return end
        grab, held = g, held or g
        log("grab " .. (g and "held" or "free"))
        draw()
      end,
      exit = function()
        if grab == nil and other then return watch(other) end  -- grabbed before the watch began
        grab = nil
        draw()
      end,
    })
  end
  watch("grabs", "releases")
  awesome.connect_signal("exit", function()
    if type(pid) == "number" then awesome.kill(pid, compat.unix_signal("SIGTERM")) end
  end)
end

local function begin_step()
  keys, echo, hint, start_view = 0, {}, nil, view()
  draw()
end

-- the goal, after anything that may have changed the document
local function check()
  if state ~= "step" or not (s and s.valid) then return end
  local v = view()
  local st = lesson.steps[step_i]
  if tutor.check(lesson, step_i, v) then
    scores[step_i] = { keys = keys, par = st.par, text = tutor.score(keys, st.par) }
    log(("step %d done (%d keys)"):format(step_i, keys))
    step_i = step_i + 1
    if step_i > #lesson.steps then state = "done"; log("done"); return draw() end
    return begin_step()
  end
  hint = tutor.explain(start_view, v, tutor.words(lesson))
  draw()
end

local queued = false
local function recheck()
  if queued then return end
  queued = true
  gears.timer.delayed_call(function() queued = false; check() end)
end

-- every word on its line, in the setup's order, the cursor word focused
local function arrange(by_name)
  local tags = s.tags
  for i, line in ipairs(lesson.setup) do
    local t = tags[i]
    for _, title in ipairs(line) do
      local c = by_name[title]
      if c and c.valid then c:tags({ t }) end
    end
    -- mod+j order is the client list's: swap each word into its place
    for j, title in ipairs(line) do
      local want = by_name[title]
      local list = {}
      for _, c in ipairs(client.get(s)) do
        for _, ct in ipairs(c:tags()) do if ct == t then list[#list + 1] = c; break end end
      end
      if want and want.valid and list[j] and list[j] ~= want then want:swap(list[j]) end
    end
  end
  local c = by_name[lesson.cursor]
  if c and c.valid then
    c.first_tag:view_only()
    client.focus = c
  end
end

-- spawn the words one by one (each waits for the previous to map), so they
-- come up in order on the first line; arrange then places them
local function setup(done)
  local queue, by_name = {}, {}
  for _, line in ipairs(lesson.setup) do
    for _, w in ipairs(line) do queue[#queue + 1] = w end
  end
  -- one line per setup line (vimado/liner; the session starts with one)
  local liner = require("vimado.liner")
  for i = #s.tags + 1, #lesson.setup do liner.insert(s, i) end
  -- the lessons speak of tile's places (lesson 9: "top, right of left", the
  -- master), not of a new line's default scroll (ADR 0027)
  for _, t in ipairs(s.tags) do awful.layout.set(awful.layout.suit.tile, t) end
  local figlet, i, timer, finished = has_figlet(), 0, nil, false
  local function finish()
    if finished then return end
    finished = true
    if timer then timer:stop() end
    arrange(by_name)
    done()
  end
  local function nxt()
    i = i + 1
    if i > #queue then return finish() end
    -- on the tutor's screen, not the focused one (multi-head)
    awful.spawn(tutor.argv(queue[i], figlet, (lesson.classes or {})[queue[i]]), { screen = s, tag = s.tags[1] })
  end
  client.connect_signal(compat.signal("manage"), function(c)
    if finished or state ~= "setup" then return end
    local w = queue[i]
    if w and c.name == w and not by_name[w] then
      by_name[w] = c
      nxt()
    end
  end)
  timer = gears.timer.start_new(SETUP_TIMEOUT, function()
    if not finished then
      require("vimado.compat").notify{ title = "vimado tutor", text = "not every word opened: is xterm installed?" }
      finish()
    end
    return false
  end)
  nxt()
end

-- VIMADO_TUTOR's value: a lesson id or number
function M.start(id)
  local l, n = tutor.find(id)
  if not l then
    gears.debug.print_warning("vimado: tutor: no lesson " .. tostring(id) .. "; starting the first")
    l, n = tutor.LESSONS[1], 1
  end
  lesson, index = l, n
  s = screen.primary
  make_panel()
  draw()
  if host then watch_grab() end
  awesome.connect_signal("vimado::keys", function(ks)
    heard = true
    if state ~= "step" then return end
    for _, k in ipairs(ks) do echo[#echo + 1] = require("vimado.modal").display(k) end
    keys = keys + #ks
    draw()
    recheck()
  end)
  for _, sig in ipairs({ "vimado::modal", "vimado::lines", "vimado::folds", "vimado::paragraphs",
      "vimado::palette" }) do
    awesome.connect_signal(sig, recheck)
  end
  for _, sig in ipairs({ "manage", "unmanage", "tagged", "untagged", "focus", "swapped",
      "property::minimized", "property::hidden", "property::floating", "property::maximized",
      "property::fullscreen", "property::ontop", "property::vimado_mark" }) do
    client.connect_signal(compat.signal(sig), recheck)
  end
  -- after startup: the first line exists and awesome manages new windows
  gears.timer.delayed_call(function()
    setup(function()
      state = "step"
      log("ready")
      begin_step()
    end)
  end)
end

return M
