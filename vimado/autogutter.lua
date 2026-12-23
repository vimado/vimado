-- gutter = "auto" (#765): the gutter shows on a screen with two or more lines
-- that hold clients and hides with one; Zb pins the choice (vimado/gutter.lua).
-- Lines are counted on vimado::lines and client tag changes, coalesced to one
-- count a screen a main-loop turn; a line switch counts nothing. Runtime.
local gutter = require("vimado.gutter")
local config = require("vimado.config")

local M = {}

-- clients per line of s; scratchpads and sticky clients are on no line
local function counts(s)
  local out = {}
  for i, t in ipairs(s.tags) do
    local n = 0
    for _, c in ipairs(t:clients()) do
      if not (c.sticky or c.vimado_scratch) then n = n + 1 end
    end
    out[i] = n
  end
  return out
end

local function held(s) return gutter.held(counts(s)) end

-- should s show its gutter now?
function M.want(s)
  return gutter.want(config.gutter, s.vimado_gutter_pin, held(s))
end

local function apply(s)
  if s.valid then require("vimado.sidebar").show(s, M.want(s)) end
end

-- Zb on s: flip what shows, pin or unpin (gutter.zb)
function M.zb(s)
  local shown = require("vimado.sidebar").shown(s)
  s.vimado_gutter_pin = gutter.zb(s.vimado_gutter_pin, shown, held(s))
  apply(s)
end

local pending, queued = {}, false

local function flush()
  queued = false
  local list = pending
  pending = {}
  for s in pairs(list) do apply(s) end
end

local function queue(s)
  if not s then return end
  pending[s] = true
  if not queued then
    queued = true
    require("gears").timer.delayed_call(flush)
  end
end

local function queue_all() for s in screen do queue(s) end end

local wired = false

function M.setup()
  if wired or config.gutter ~= "auto" then return end
  wired = true
  awesome.connect_signal("vimado::lines", queue)
  local function on_tag(_, t) queue(t.screen) end
  client.connect_signal("tagged", on_tag)
  client.connect_signal("untagged", on_tag)
  local function on_client(c) queue(c.screen) end
  client.connect_signal("unmanage", on_client)
  client.connect_signal("property::sticky", on_client)
  client.connect_signal("property::vimado_scratch", on_client)
  -- the old screen is gone from c by now: recount them all
  client.connect_signal("property::screen", queue_all)
end

return M
