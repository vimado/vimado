-- vimado/mcp/logring.lua — vimado's own log lines (startup and runtime errors,
-- warnings, the MCP audit) in a bounded ring, so an agent can read them
-- without finding awesome's stderr. Subscribers get each new line (MCP
-- logging notifications). Text is clipped: errors can quote window titles.
-- Pure: no AwesomeWM requires.
local luacompat = require("vimado.luacompat")
local transport = require("vimado.mcp.transport")

local M = {}

M.SIZE = 500
M.MAX_TEXT = 2000
-- MCP's (RFC 5424) levels vimado uses, low to high
M.LEVELS = { "debug", "info", "warning", "error" }
local RANK = {}
for i, l in ipairs(M.LEVELS) do RANK[l] = i end

function M.rank(level) return RANK[level] end
function M.at_least(level, min) return RANK[level] >= RANK[min] end

-- awesome 4.3's naughty.notify warns with the title and text when no screen is
-- available (RandR mid-change): keep them out of vimado_log, which is default-on
-- while notification content is opt-in (policy's private tier)
local NO_SCREEN = "naughty.notify: there is no screen available to display the following notification:"
-- vimado AI's parse errors quote the LLM's reply, which echoes the user's chat
-- (vimado/ai/ollama.lua parse_response): keep the reason, cut the excerpt
local AI_REPLY = { "^(vimado AI: .-LLM response content is not valid JSON[^:]*: )",
                   "^(vimado AI: .-envelope missing 'type' field: )",
                   -- names the LLM chose (vimado/ai/init.lua reject)
                   "^(vimado AI: Unknown action: )", "^(vimado AI: Unsupported response type: )" }
function M.scrub(text)
  if text:sub(1, #NO_SCREEN) == NO_SCREEN then return NO_SCREEN .. " (title and text withheld)" end
  for _, pat in ipairs(AI_REPLY) do
    local head = text:match(pat)
    if head then return head .. "(reply withheld)" end
  end
  return text
end

local Ring = {}
Ring.__index = Ring

function M.new(size) return setmetatable({ size = size or M.SIZE, seq = 0, items = {}, subs = {} }, Ring) end

function Ring:push(level, source, text)
  self.seq = self.seq + 1
  local e = { seq = self.seq, level = level, source = source, text = transport.clip(text, M.MAX_TEXT) }
  self.items[(self.seq - 1) % self.size + 1] = e
  for fn in pairs(self.subs) do
    -- a broken subscriber (a closed session) must not break logging
    if not pcall(fn, e) then self.subs[fn] = nil end
  end
end

-- opts.lines (default all), opts.level (minimum, default "debug"): oldest first
function Ring:tail(opts)
  local min = RANK[opts.level or "debug"]
  local out = {}
  local first = math.max(1, self.seq - self.size + 1)
  for s = first, self.seq do
    local e = self.items[(s - 1) % self.size + 1]
    if RANK[e.level] >= min then out[#out + 1] = e end
  end
  local n = opts.lines
  if n and #out > n then out = { luacompat.unpack(out, #out - n + 1) } end
  return out
end

-- fn(entry) on every push; returns the unsubscribe function
function Ring:subscribe(fn)
  self.subs[fn] = true
  return function() self.subs[fn] = nil end
end

-- the one ring of this awesome process
M.default = M.new()

return M
