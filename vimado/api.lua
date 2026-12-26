-- vimado/api.lua — the public API for user modules (#649, ADR 0029): the one
-- vimado.* module promised stable, semver'd by `version` (docs/API.md; every
-- change gets a CHANGELOG `### API` line). Thin wrappers over vimado's
-- internals, which stay free to change. Every user function vimado calls takes
-- one ctx table and runs through vimado/guard.lua. The checks and the signal
-- payloads are pure; the rest requires awful & co inside functions, so busted
-- loads this file.
local guard = require("vimado.guard")

local M = {}

M.version = "1.0.0"

-- The public signals: name -> { when, fields, shape }. `when` and `fields`
-- are the contract's data, rendered into docs/API.md's signals table by
-- bin/gen-api.lua (make gen-api / check-api); `fields` is { { name, note? },
-- ... } and `shape(...)` turns an emit's arguments into the promised ctx,
-- which api.on calls. Only these fields are promised; the internal signal may
-- carry more (modal's `table`). spec/api_spec.lua holds each `shape` to its
-- `fields`.
local function field_names(fields, from)
  local out = {}
  for i = from or 1, #fields do out[#out + 1] = fields[i][1] end
  return out
end

local MODAL_FIELDS = {
  { "event", '`"enter"`, `"state"`, `"exit"`' },
  { "mode" }, { "mode_label" }, { "label" }, { "pending" }, { "count" },
  { "keys", "the keys typed so far" }, { "once" },
  { "recording", "the macro register, or nil" },
}
local MODAL = field_names(MODAL_FIELDS, 2)  -- everything but event, from `info`
M.SIGNALS = {
  ["vimado::modal"] = {
    when = "a modal mode enters, changes state or exits",
    fields = MODAL_FIELDS,
    shape = function(event, info)
      local ctx = { event = event }
      for _, k in ipairs(MODAL) do ctx[k] = (info or {})[k] end
      return ctx
    end,
  },
  ["vimado::lines"] = {
    when = "a line is made or deleted",
    fields = { { "screen" }, { "at", "its index" }, { "delta", "`1` made, `-1` deleted" } },
    shape = function(s, at, delta) return { screen = s, at = at, delta = delta } end,
  },
  ["vimado::line_moved"] = {
    when = "a line is moved",
    fields = { { "screen" }, { "from" }, { "to" } },
    shape = function(s, from, to) return { screen = s, from = from, to = to } end,
  },
  ["vimado::zen"] = {
    when = "zen mode turns on or off on a screen",
    fields = { { "screen" }, { "on" } },
    shape = function(s, on) return { screen = s, on = on } end,
  },
  ["vimado::battery"] = {
    when = "every battery poll with a reading",
    fields = { { "level", '`"ok"`, `"low"`, `"critical"`' }, { "pct", "0-100" }, { "charging" } },
    shape = function(b)
      b = b or {}
      return { level = b.level, pct = b.pct, charging = b.charging }
    end,
  },
  ["vimado::registers"] = {
    when = "a register's content changed",
    fields = {},
    shape = function() return {} end,
  },
}

local function names()
  local out = {}
  for k in pairs(M.SIGNALS) do out[#out + 1] = k end
  table.sort(out)
  return table.concat(out, ", ")
end

-- the `init` knob: a list of functions -> nil | error string (settings)
function M.check_init(v)
  local msg = "'init' must be a list of functions, like { require(\"mine\").start }"
  if type(v) ~= "table" then return msg end
  for k in pairs(v) do
    if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > #v then return msg end
  end
  for i, fn in ipairs(v) do
    if type(fn) ~= "function" then return ("'init[%d]' must be a function"):format(i) end
  end
end

-- a function vimado calls: logged every time, toasted once per site (guard)
local function called(fn, site) return guard.wrap(fn, site, { title = "vimado · api" }) end

-- a function the user's pick runs: toasted on every error, as keys are
local function pressed(fn, site)
  site = guard.site(fn, site)
  return function(ctx)
    local ok, err = guard.protect(fn, ctx)
    if ok then return end
    require("gears").debug.print_warning(("vimado: %s: %s"):format(site, err.trace))
    M.toast(("%s: %s"):format(site, err.msg), { title = "vimado · api", critical = true })
  end
end

-- init's functions, each fn({}) once per start (after setup, on a restart too)
function M.run_init(list)
  for i, fn in ipairs(list or {}) do called(fn, ("init[%d]"):format(i))({}) end
end

-- api.on(name, fn) -> undo: fn(ctx) on every emit of a public signal
function M.on(name, fn)
  local sig = M.SIGNALS[name]
  if not sig then error(("vimado.api.on: %q is not a public signal (one of: %s)"):format(tostring(name), names()), 2) end
  if type(fn) ~= "function" then error("vimado.api.on: fn must be a function", 2) end
  local run = called(fn, ("api.on(%s)"):format(name))
  local function handler(...) run(sig.shape(...)) end
  awesome.connect_signal(name, handler)
  local done = false
  return function()
    if done then return end
    done = true
    awesome.disconnect_signal(name, handler)
  end
end

-- ── ink ─────────────────────────────────────────────────────────────────────
M.ink = {}

local function ink_ctx(st) return { name = st.name, color = st.color, soft = st.soft } end

-- -> { name, color, soft }: the active accent (a copy)
function M.ink.current() return ink_ctx(require("vimado.ink").current()) end

-- fn(ctx { name, color, soft }) on every accent change -> undo
function M.ink.subscribe(fn)
  if type(fn) ~= "function" then error("vimado.api.ink.subscribe: fn must be a function", 2) end
  local ink = require("vimado.ink")
  local run = called(fn, "api.ink.subscribe")
  local handle = ink.subscribe(function(st) run(ink_ctx(st)) end)
  return function() ink.unsubscribe(handle) end
end

-- ── clients and lines ───────────────────────────────────────────────────────
M.client, M.line = {}, {}

-- -> the focused client, or nil
function M.client.focused() return client.focus end

-- c (default the focused one) to line n of its screen; past the last line,
-- to a new last line (as mod+shift+n)
function M.client.move(c, n)
  if type(n) ~= "number" or n % 1 ~= 0 or n < 1 then error("vimado.api.client.move: n must be a line number", 2) end
  require("vimado.modes.cmd").move_to_tag(n, c)
end

-- -> the active line (tag) of screen s (default the focused one)
function M.line.active(s)
  return require("vimado.aux").primary_tag(s or require("awful").screen.focused())
end

-- a new last line on opts.screen (default the focused one), named opts.name
-- -> its tag, or nil at max_lines (vimado toasts why)
function M.line.new(opts)
  opts = opts or {}
  local s = opts.screen or require("awful").screen.focused()
  return require("vimado.liner").insert(s, #s.tags + 1, { name = opts.name })
end

-- ── toast, pick, spawn ──────────────────────────────────────────────────────

-- text (plain, not markup) as a notification; opts: { title, critical }
function M.toast(text, opts)
  opts = opts or {}
  local naughty, gstring = require("naughty"), require("gears").string
  require("vimado.compat").notify{
    preset = opts.critical and naughty.config.presets.critical or naughty.config.presets.normal,
    title = opts.title and gstring.xml_escape(tostring(opts.title)) or nil,
    text = gstring.xml_escape(tostring(text)) }
end

-- rows { { label, hint? } } in the palette's pick list; Enter calls
-- on_pick(ctx { row, query }), row the caller's own table. opts: { title }.
-- It opens on the next main-loop turn: a key's action may still hold a grabber.
function M.pick(rows, on_pick, opts)
  if type(rows) ~= "table" then error("vimado.api.pick: rows must be a list", 2) end
  for i, r in ipairs(rows) do
    if type(r) ~= "table" or type(r.label) ~= "string" then
      error(("vimado.api.pick: rows[%d] needs a string label"):format(i), 2)
    end
  end
  if type(on_pick) ~= "function" then error("vimado.api.pick: on_pick must be a function", 2) end
  opts = opts or {}
  local list, src = {}, {}
  for i, r in ipairs(rows) do
    list[i] = { label = r.label, hint = r.hint and tostring(r.hint) or nil }
    src[list[i]] = r
  end
  local run = pressed(on_pick, "api.pick")
  require("gears").timer.delayed_call(function()
    require("vimado.cmdpalette").open{ rows = list, title = opts.title,
      on_pick = function(row, query) if row then run({ row = src[row], query = query }) end end }
  end)
end

-- argv (a list of strings, no shell) -> pid | nil (vimado toasts why it could
-- not start). With on_exit: on_exit(ctx { stdout, stderr, reason, code }).
function M.spawn(argv, on_exit)
  if type(argv) ~= "table" or #argv == 0 then error("vimado.api.spawn: argv must be a list of strings", 2) end
  for i, a in ipairs(argv) do
    if type(a) ~= "string" then error(("vimado.api.spawn: argv[%d] must be a string"):format(i), 2) end
  end
  if on_exit ~= nil and type(on_exit) ~= "function" then error("vimado.api.spawn: on_exit must be a function", 2) end
  local spawn = require("vimado.spawn")
  if not on_exit then
    local pid = spawn.run(argv)
    return type(pid) == "number" and pid or nil
  end
  local run = called(on_exit, "api.spawn")
  local pid = require("awful").spawn.easy_async(argv, function(stdout, stderr, reason, code)
    run({ stdout = stdout, stderr = stderr, reason = reason, code = code })
  end)
  if type(pid) ~= "number" then spawn.failed(pid); return nil end
  return pid
end

-- ── draw ────────────────────────────────────────────────────────────────────
-- vimado/draw's primitives a cell needs; their promised options are in docs/API.md
M.draw = setmetatable({}, { __index = function(t, k)
  if k ~= "canvas" and k ~= "row" and k ~= "spark" and k ~= "label" then return nil end
  local fn = require("vimado.draw")[k]
  rawset(t, k, fn)
  return fn
end })

return M
