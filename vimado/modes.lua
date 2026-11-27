-- vimado/modes.lua — runs vimado/modal keytables on awful.keygrabber (#156, ADR 0011).
-- One mode runs at a time. A mode is registered by name with its keytable;
-- enter() starts it, and Escape (handled inside the automaton) or the
-- keytable's timeout ends it. An action may enter() another mode or exit().
--
-- Signal: awesome "vimado::modal" (event, info), for the bar chip, the keyhint
-- and MCP. event is "enter", "state" (the pending keys, count or sub-state
-- changed) or "exit". info is M.info() at that moment: { mode, label, pending
-- ("3g"), count, keys (the pending sub-state keys), table (the current
-- keytable) }; on "exit" it is { mode } only.
--
-- Releases: awful.keygrabber (4.3) reports keysyms, not keycodes, so a
-- { press=, release= } entry matches its release by the case-folded keysym
-- (vimado/modal.lua). A shifted symbol (">") released after Shift arrives as
-- another keysym ("period") and its release entry doesn't run.
--
-- Runtime module: nothing grabs or connects until setup() / enter().
local awful = require("awful")
local gears = require("gears")
local modal = require("vimado.modal")
local settings = require("vimado.settings")
local keymap = require("vimado.mcp.keymap")
local logring = require("vimado.mcp.logring")

local M = {}

local registry = {}  -- name -> { keytable, opts, undo }
local cur            -- the running modal state, or nil
local grabber, timer
-- bumped on every enter and exit: a batch of actions stops once one of them
-- switched or left the mode, so the rest don't run against a stale state
local run = 0

-- enter/exit lines only: the session log (stderr) and vimado_log over MCP.
-- Keys are not logged.
local function log(line)
  io.stderr:write("vimado: modal: ", line, "\n")
  logring.default:push("info", "modal", line)
end

local function protected(fn, ...)
  local ok, ret = xpcall(fn, debug.traceback, ...)
  if not ok then gears.debug.print_warning("vimado: modal: " .. tostring(ret)) end
  return ok, ret
end

local function emit(event, info) awesome.emit_signal("vimado::modal", event, info) end

local function stop_timer()
  if timer then timer:stop(); timer = nil end
end

-- the running mode as the chrome reads it, or nil
function M.info()
  if not cur then return nil end
  local keys = {}
  for i, k in ipairs(cur.path) do keys[i] = k end
  return { mode = cur.name, label = cur.label, pending = modal.pending(cur), count = cur.count,
           keys = keys, table = cur.table }
end

-- name -> keytable [, opts]: timeout (seconds of no key before the pending
-- keys clear, then the mode exits), single_shot, on_enter(info), on_exit().
-- Registering again replaces the mode (the next enter() uses it).
function M.register(name, keytable, opts)
  opts = opts or {}
  -- fail at registration, not at the first mod+;
  modal.start(keytable, { name = name, timeout = opts.timeout, single_shot = opts.single_shot })
  registry[name] = { keytable = keytable, opts = opts, undo = registry[name] and registry[name].undo }
end

local arm

-- run one feed/cancel result: the actions in order, then signal and re-arm
local function apply(st, actions)
  local id, before = run, cur
  cur = st
  for _, a in ipairs(actions) do
    if a.kind == "exit" then M.exit(); return end
    local ok, ret = protected(a.fn, a.ctx)
    if run ~= id then return end
    if ok and a.kind == "run" then cur = modal.record(cur, ret) end
  end
  if cur.table ~= before.table or modal.pending(cur) ~= modal.pending(before) then
    emit("state", M.info())
  end
  arm()
end

-- the automaton's timeout restarts on every key
function arm()
  stop_timer()
  if not (cur and cur.timeout) then return end
  local id = run
  timer = gears.timer.start_new(cur.timeout, function()
    timer = nil
    if cur and run == id then apply(modal.cancel(cur)) end
    return false
  end)
end

local function on_key(mods, key, event)
  if cur then apply(modal.feed(cur, mods, key, event)) end
end

function M.exit()
  if not cur then return end
  local name = cur.name
  local m = registry[name]
  m.undo = cur.undo
  run = run + 1
  cur = nil
  stop_timer()
  if grabber then awful.keygrabber.stop(grabber); grabber = nil end
  log("exit " .. name)
  if m.opts.on_exit then protected(m.opts.on_exit) end
  emit("exit", { mode = name })
end

-- start mode `name`, leaving the running one first
function M.enter(name)
  local m = registry[name]
  if not m then error(("modes: no mode %q"):format(tostring(name)), 2) end
  M.exit()
  run = run + 1
  cur = modal.start(m.keytable, { name = name, timeout = m.opts.timeout,
                                  single_shot = m.opts.single_shot, undo = m.undo })
  -- the entry key's own releases reach the grabber too; modal drops releases
  -- it holds no entry for
  grabber = awful.keygrabber.run(on_key)
  log("enter " .. name)
  local id = run
  if m.opts.on_enter then protected(m.opts.on_enter, M.info()) end
  if run ~= id then return end
  emit("enter", M.info())
  arm()
end

-- the awful.key that enters `mode` on `combo` (config.modal.key), or nil
-- with a warning when the combo is already bound in `global` or `client`
-- (key objects, compared as vimado/mcp/keymap.lua's list_keys does)
function M.entry_key(combo, mode, global, client)
  local mods, key = settings.key_combo(combo)
  local ignore = awful.key.ignore_modifiers
  local want = keymap.combo(mods, key, ignore)
  for _, set in ipairs({ global or {}, client or {} }) do
    for _, k in ipairs(set) do
      if keymap.combo(k.modifiers, k.key, ignore) == want then
        gears.debug.print_warning(("vimado: modal.key %s is bound already; modal entry not bound"):format(combo))
        return nil
      end
    end
  end
  return awful.key(mods, key, function() M.enter(mode) end,
    { description = "enter " .. mode .. " mode", group = "modal" })
end

local connected = false

-- leave the mode on restart and when a screen goes (a mode may hold per-screen
-- state); once per session
function M.setup()
  if connected then return end
  connected = true
  awesome.connect_signal("exit", function() M.exit() end)
  screen.connect_signal("removed", function() M.exit() end)
end

return M
