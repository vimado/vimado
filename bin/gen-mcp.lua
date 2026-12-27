-- bin/gen-mcp.lua — docs/mcp.md's generated blocks.
-- Usage: lua5.3 bin/gen-mcp.lua <doc> > <out> (make gen-mcp / check-mcp), from
-- the checkout root. Rewrites the blocks between <!-- gen:mcp:<block>:start -->
-- and <!-- gen:mcp:<block>:end -->: `tiers` (the tier table) and `tools` (every
-- tool's tier, description and arguments, #828). The prose around them stays as
-- written.
--
-- The tool lists and the defaults are policy.lua's TIERS / ORDER /
-- DEFAULT_ALLOW; descriptions and arguments are the tools' own, loaded from
-- vimado/mcp/tools (their module bodies need no AwesomeWM). The security notes a
-- tier table cell carries (a tool's parenthetical, a tier's default reason) are
-- not policy data: they live here and are kept in the generated cell. An off
-- tier without a reason, a note for a tool no tier lists, a tool without a tier
-- or a tier's tool no module has, and a schema this can't show are errors.
local policy = require("vimado.mcp.policy")
local registry = require("vimado.mcp.registry")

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

local function tiers()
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

-- ── tools ────────────────────────────────────────────────────────────────

-- what of a property's schema the table shows; anything else would be dropped in silence
local SHOWN = { type = true, description = true, enum = true, items = true, minimum = true,
  maximum = true, minLength = true, maxLength = true, maxItems = true }

-- outside code spans a renderer takes `<name>` for a tag and a pair of `~` for a strikethrough
local function prose(s)
  return (s:gsub("[%w_./~-]*[<~][%w_./<>~-]*", function(word)
    if not (word:match("<[%w_]+>") or word:match("^~/")) then return word end
    local bare, dot = word:match("^(.-)(%.?)$")
    return "`" .. bare .. "`" .. dot
  end))
end

-- `help mcp` shows the file in a pager
local function wrap(s, out)
  local line
  for word in s:gmatch("%S+") do
    if line and #line + 1 + #word > 110 then out[#out + 1], line = line, nil end
    line = line and line .. " " .. word or word
  end
  out[#out + 1] = line
end

local function range(min, max, unit)
  if min and max then return (", %d to %d%s"):format(min, max, unit) end
  if min then return (", %d%s or more"):format(min, unit) end
  if max then return (", at most %d%s"):format(max, unit) end
  return ""
end

local function type_text(where, p)
  for k in pairs(p) do
    if not SHOWN[k] then fail(("%s: schema key %q isn't shown"):format(where, k)) end
  end
  if p.enum then
    local values = {}
    for i, v in ipairs(p.enum) do values[i] = ("`%q`"):format(v) end
    return table.concat(values, ", ")
  end
  local out = p.type or "any"
  if p.items then out = out .. " of " .. type_text(where .. "[]", p.items) end
  return out .. range(p.minimum, p.maximum, "") .. range(p.minLength, p.maxLength, " characters")
    .. range(nil, p.maxItems, " items")
end

local function load_tools()
  local reg = registry.new()
  for _, mod in ipairs(require("vimado.mcp").TOOLS) do
    for _, t in ipairs(require("vimado.mcp.tools." .. mod)) do reg:add(t) end
  end
  return reg
end

local function tools()
  local reg = load_tools()
  local on = {}
  for _, tier in ipairs(policy.DEFAULT_ALLOW) do on[tier] = true end
  local out = {}
  local function add(line) out[#out + 1] = line end
  for _, tier in ipairs(policy.ORDER) do
    local served = on[tier] and "on by default" or "off by default"
    if tier == "dev" then served = served .. ", served only in a [nested session](#dev-tier-nested-sessions-only)" end
    for _, name in ipairs(policy.TIERS[tier]) do
      local tool = reg:get(name) or fail(("no tool module has %q"):format(name))
      local schema = tool.inputSchema
      add("")
      add("### " .. name)
      add("")
      add(("Tier `%s`: %s."):format(tier, served))
      add("")
      wrap(prose(tool.description), out)
      add("")
      local required, args = {}, {}
      for _, k in ipairs(schema.required or {}) do required[k] = true end
      for k in pairs(schema.properties) do args[#args + 1] = k end
      -- required first, then by name
      table.sort(args, function(x, y)
        if (required[x] == true) ~= (required[y] == true) then return required[x] == true end
        return x < y
      end)
      if #args == 0 then
        add("No arguments.")
      else
        add("| argument | type | required | what |")
        add("|---|---|---|---|")
        for _, k in ipairs(args) do
          local p = schema.properties[k]
          add(("| `%s` | %s | %s | %s |"):format(k, cell(type_text(name .. "." .. k, p)), required[k] and "yes" or "no",
            cell(prose(p.description or ""))))
        end
      end
    end
  end
  add("")
  return out
end

local BLOCKS = { tiers = tiers, tools = tools }

local path = arg[1] or error("usage: lua5.3 bin/gen-mcp.lua <doc>")
local f = io.open(path) or fail("can't read " .. path)
local lines = {}
for line in f:lines() do lines[#lines + 1] = line end
f:close()

local out, block, done = {}, nil, {}
for n, line in ipairs(lines) do
  local start = line:match("^<!%-%- gen:mcp:([%w_-]+):start %-%->$")
  local stop = line:match("^<!%-%- gen:mcp:([%w_-]+):end %-%->$")
  if start then
    if block then fail(("line %d: %s starts inside %s"):format(n, start, block)) end
    if not BLOCKS[start] then fail(("line %d: unknown block %q"):format(n, start)) end
    block = start
    out[#out + 1] = line
  elseif stop then
    if stop ~= block then fail(("line %d: %s ends outside its block"):format(n, stop)) end
    for _, l in ipairs(BLOCKS[block]()) do out[#out + 1] = l end
    out[#out + 1] = line
    done[block], block = true, nil
  elseif block then
    -- the old block: dropped, regenerated
  else
    out[#out + 1] = line
  end
end
if block then fail(block .. " has no end marker") end
for _, name in ipairs({ "tiers", "tools" }) do
  if not done[name] then fail(("no <!-- gen:mcp:%s:start --> block in %s"):format(name, path)) end
end
io.write(table.concat(out, "\n"), "\n")
