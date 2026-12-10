-- vimado/revealer.lua — while a modal mode holds (vimado::modal), raise every
-- screen's wibar and aux bar above a fullscreen client (vimado/reveal.lua,
-- #328); put them back on exit. Only `ontop` changes: a hidden aux bar stays
-- hidden, focus and fullscreen stay as they were. Off with modal.reveal = false.
local gears = require("gears")
local config = require("vimado.config")
local reveal = require("vimado.reveal")

local M = {}

local st = reveal.new()
local saved = setmetatable({}, { __mode = "k" })  -- bar -> its own ontop while raised
local queued = false

local function apply()
  queued = false
  local active = reveal.active(st)
  for s in screen do
    for _, bar in ipairs({ s.mywibar, s.myauxbar }) do
      local ontop
      ontop, saved[bar] = reveal.bar(active, saved[bar], bar.ontop)
      if bar.ontop ~= ontop then bar.ontop = ontop end
    end
  end
end

-- an exit + enter pair (normal -> visual, the palette's query modes) lands
-- as one restack, after both signals
local function queue()
  if queued then return end
  queued = true
  gears.timer.delayed_call(apply)
end

-- reason: "modal" here, "zen" for #331
function M.hold(reason) reveal.hold(st, reason); queue() end
function M.release(reason) reveal.release(st, reason); queue() end

function M.setup()
  if not (config.modal and config.modal.reveal) then return end
  awesome.connect_signal("vimado::modal", function(event)
    if event == "exit" then M.release("modal") else M.hold("modal") end
  end)
end

return M
