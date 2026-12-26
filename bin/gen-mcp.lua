-- bin/gen-mcp.lua — docs/mcp.md's tier table from vimado/mcp/policy.lua.
-- Usage: lua5.3 bin/gen-mcp.lua <doc> > <out> (make gen-mcp / check-mcp), from
-- the checkout root. Rewrites the block between
-- <!-- gen:mcp:tiers:start --> and <!-- gen:mcp:tiers:end -->; the prose
-- around it stays as written.
--
-- The tool lists and the defaults are policy.lua's TIERS / ORDER /
-- DEFAULT_ALLOW. The security notes a cell carries (a tool's parenthetical,
-- a tier's default reason) are not policy data: they live here and are kept
-- in the generated cell. An off tier without a reason, or a note for a tool
-- no tier lists, is an error.
local policy = require("vimado.mcp.policy")

local function fail(msg)
  io.stderr:write("gen-mcp: ", msg, "\n")
  os.exit(1)
end

-- tool -> the parenthetical after its name. Security information (withheld
-- fields, kill_window and frozen clients, screenshot_diff's image): never drop
-- one when a tool moves tier.
local NOTE = {
  kill_window = "(thaws a [frozen](KEYBINDINGS.md#global-keys) client first, or it could not answer the close)",
  spawn = "(an argv list, no shell)",
  screenshot = "(screen, wibar, sidebar or one window, PNG)",
  screenshot_diff = "(its diff image only with `screen` too; otherwise the changed fraction alone)",
}

-- what follows a tier's tool list
local SUFFIX = {
  read = "; the [resources](#resources)",
  private = "; window titles and the player's track in the read tools ([withheld fields](#withheld-fields))",
}

-- a tier that is off by default: what follows "off" in its default cell. The
-- reason is security information too, and lives here as data. On/off itself
-- comes from policy.DEFAULT_ALLOW, never from this table.
local REASON = {
  private = ": messages, login codes, mail subjects, URLs",
  screen = ": the screen can show secrets",
  danger = ": data loss, arbitrary programs",
  dev = ", and only in a [nested session](#dev-tier-nested-sessions-only)",
}

local function cell(s) return (s:gsub("|", "\\|")) end

-- fail on a note for a tool no tier lists, so a rename can't leave one behind
local listed = {}
for _, names in pairs(policy.TIERS) do
  for _, n in ipairs(names) do listed[n] = true end
end
for n in pairs(NOTE) do
  if not listed[n] then fail(("note for unknown tool %q"):format(n)) end
end

-- every tier the policy has must be in ORDER, or the table would miss it
local in_order = {}
for _, tier in ipairs(policy.ORDER) do in_order[tier] = true end
for tier in pairs(policy.TIERS) do
  if not in_order[tier] then fail(("tier %q is not in policy.ORDER"):format(tier)) end
end

local function render()
  local out = { "| tier | tools | default |", "|------|-------|---------|" }
  local on = {}
  for _, tier in ipairs(policy.DEFAULT_ALLOW) do on[tier] = true end
  for _, tier in ipairs(policy.ORDER) do
    local names = policy.TIERS[tier]
    if not names then fail(("policy.ORDER names tier %q with no TIERS entry"):format(tier)) end
    local default
    if on[tier] then
      default = "on"
    else
      if not REASON[tier] then fail(("no default reason for tier %q"):format(tier)) end
      default = "off" .. REASON[tier]
    end
    local parts = {}
    for _, n in ipairs(names) do
      parts[#parts + 1] = "`" .. n .. "`" .. (NOTE[n] and (" " .. NOTE[n]) or "")
    end
    local tools = table.concat(parts, ", ") .. (SUFFIX[tier] or "")
    out[#out + 1] = ("| `%s` | %s | %s |"):format(tier, cell(tools), cell(default))
  end
  return out
end

local path = arg[1] or error("usage: lua5.3 bin/gen-mcp.lua <doc>")
local f = io.open(path) or fail("can't read " .. path)
local lines = {}
for line in f:lines() do lines[#lines + 1] = line end
f:close()

local out, block, done = {}, nil, false
for n, line in ipairs(lines) do
  local start = line:match("^<!%-%- gen:mcp:([%w_-]+):start %-%->$")
  local stop = line:match("^<!%-%- gen:mcp:([%w_-]+):end %-%->$")
  if start then
    if block then fail(("line %d: %s starts inside %s"):format(n, start, block)) end
    if start ~= "tiers" then fail(("line %d: unknown block %q"):format(n, start)) end
    block = start
    out[#out + 1] = line
  elseif stop then
    if stop ~= block then fail(("line %d: %s ends outside its block"):format(n, stop)) end
    for _, l in ipairs(render()) do out[#out + 1] = l end
    out[#out + 1] = line
    done, block = true, nil
  elseif block then
    -- the old table: dropped, regenerated from policy
  else
    out[#out + 1] = line
  end
end
if block then fail(block .. " has no end marker") end
if not done then fail(("no <!-- gen:mcp:tiers:start --> block in %s"):format(path)) end
io.write(table.concat(out, "\n"), "\n")
