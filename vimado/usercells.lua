-- vimado/usercells.lua — the `cells` knob (#655, ADR 0029): polled cells of
-- your own, placed by name in `wibar.left` / `center` / `right` and
-- `gutter_sections`. A cell runs `command` (argv, no shell) or `fn(ctx)`
-- (ctx.report(output)) every `interval` s; `parse(ctx)` (ctx.output) turns
-- the output into `text`, an `alert` and a `level` (0..100, the sparkline).
-- Each placement on each screen is its own runner: the check, the parse
-- result and the runner are here; vimado/widgets/usercell.lua draws them and
-- owns the timer. Pure: spawn, the watcher, the guard and the paint are injected.
local M = {}

M.DEFAULT_INTERVAL = 5 -- s
M.SPARK_N = 15         -- samples a level sparkline keeps (the nahui cpu's)

local FIELDS = { name = true, command = true, fn = true, interval = true, parse = true }

local function is_list(t)
  if type(t) ~= "table" then return false end
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n == #t
end

-- cells, reserved (set of built-in bar / gutter ids) -> nil | error string
function M.check(cells, reserved)
  local hint = "'cells' must be a list of { name, command = argv | fn = function(ctx), interval, parse }"
  if not is_list(cells) then return hint end
  local seen = {}
  for i, c in ipairs(cells) do
    local at = ("'cells[%d]'"):format(i)
    if type(c) ~= "table" then return at .. " must be a table { name, command | fn, interval, parse }" end
    for k in pairs(c) do
      if not FIELDS[k] then
        return ("%s: unknown field %q (name, command, fn, interval, parse)"):format(at, tostring(k))
      end
    end
    local name = c.name
    if type(name) ~= "string" or not name:match("^[%w_%-]+$") then
      return at .. ".name must be a word (letters, digits, _ or -)"
    end
    at = ("'cells[%d]' (%s)"):format(i, name)
    if reserved[name] then return ("%s: %q is a built-in cell; pick another name"):format(at, name) end
    if seen[name] then return ("'cells' names %q twice"):format(name) end
    seen[name] = true
    if (c.command == nil) == (c.fn == nil) then return at .. " needs either command or fn" end
    if c.command ~= nil then
      if not is_list(c.command) or #c.command == 0 then
        return at .. ".command must be an argv list of strings (no shell), like { \"mpc\", \"current\" }"
      end
      for j, a in ipairs(c.command) do
        if type(a) ~= "string" then return ("%s.command[%d] must be a string"):format(at, j) end
      end
    elseif type(c.fn) ~= "function" then
      return at .. ".fn must be a function(ctx)"
    end
    if c.parse ~= nil and type(c.parse) ~= "function" then return at .. ".parse must be a function(ctx)" end
    local iv = c.interval
    if iv ~= nil and (type(iv) ~= "number" or iv < 1) then
      return at .. ".interval must be a number of seconds, 1 or more"
    end
  end
end

-- cells (checked) -> { name = true }
function M.names(cells)
  local out = {}
  for _, c in ipairs(cells or {}) do out[c.name] = true end
  return out
end

-- cells, name -> the spec | nil
function M.find(cells, name)
  for _, c in ipairs(cells or {}) do
    if c.name == name then return c end
  end
end

-- the first non-blank line, trimmed; "--" for none (a cell without parse)
function M.first_line(out)
  for line in tostring(out or ""):gmatch("[^\n]+") do
    local t = line:match("^%s*(.-)%s*$")
    if t ~= "" then return t end
  end
  return "--"
end

-- parse's return -> { text, alert, level } | nil (keep the last value).
-- Raises on a shape it can't draw: the runner's guard keeps the last value.
function M.result(ret)
  if ret == nil then return nil end
  local t = type(ret)
  if t == "string" or t == "number" then return { text = tostring(ret), alert = false } end
  if t ~= "table" then error(("parse must return text, a table or nil, got %s"):format(t), 0) end
  local text = ret.text
  if type(text) ~= "string" and type(text) ~= "number" then
    error("parse's table needs text (a string or number)", 0)
  end
  local level = ret.level
  if level ~= nil then
    if type(level) ~= "number" or level ~= level then error("parse's level must be a number 0..100", 0) end
    level = math.max(0, math.min(100, level))
  end
  return { text = tostring(text), alert = ret.alert == true, level = level }
end

-- what vimado_widgets_state shows as the cell's command: the argv joined, or
-- the fn's site (watchers' state holds names, never functions)
function M.what(spec, fn_site)
  if spec.command then return table.concat(spec.command, " ") end
  return fn_site
end

-- spec, deps -> runner { tick(), stop(), last, ring }
-- deps: spawn(argv, cb(stdout, stderr, reason, code)) -> pid | error string;
--   watcher (vimado/widgets/watchers handle: report, remove);
--   guard(fn, field) -> fn guarded (logged, toasted once per site; nil on a raise);
--   show(result, ring) paints a new value; push(ring, level) adds a sample.
function M.runner(spec, deps)
  local r = { last = nil, ring = {}, dead = false, inflight = false }
  local parse = spec.parse and deps.guard(function(ctx) return M.result(spec.parse(ctx)) end, "parse")
  local function apply(out)
    if r.dead then return end
    local res
    if parse then
      res = parse({ name = spec.name, output = out })
    else
      res = { text = M.first_line(out), alert = false }
    end
    if not res then return end -- nil or a raise: the last value stays
    if res.level then deps.push(r.ring, res.level) end
    r.last = res
    deps.show(res, r.ring)
  end
  local fn = spec.fn and deps.guard(spec.fn, "fn")
  function r.tick()
    if r.dead then return end
    if fn then
      fn({ name = spec.name, report = function(out)
        if r.dead then return end
        out = out == nil and "" or tostring(out)
        deps.watcher:report(out)
        apply(out)
      end })
      return
    end
    if r.inflight then return end -- the last run hasn't returned: skip a beat
    r.inflight = true
    local pid = deps.spawn(spec.command, function(out, err, reason, code)
      r.inflight = false
      if r.dead then return end
      deps.watcher:report(out, err, reason, code)
      apply(out or "")
    end)
    if type(pid) == "string" then
      r.inflight = false
      deps.watcher:report(nil, "spawn: " .. pid, "spawn", nil)
    end
  end
  function r.stop()
    r.dead = true
    deps.watcher:remove()
  end
  return r
end

return M
