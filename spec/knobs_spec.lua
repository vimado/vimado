-- vimado/knobs.lua held to what vimado accepts (#815): every knob has an entry and
-- every entry a knob, nested and unset ones included, and what an entry says of
-- types, values and bounds is tried against settings.validate.
local ref = require("vimado.knobref")
local settings = require("vimado.settings")
local defaults = require("vimado.defaults")
local ai_config = require("vimado.ai.config")

local function fn() end

-- ── a config that sets one entry ─────────────────────────────────────────

-- the key a map you name gets
local SAMPLE = { ["<id>"] = "mod+F12", ["<mode>"] = "normal", ["<key>"] = "F9", ["<name>"] = "mine" }

local action = function() return { label = "x", run = "x" } end
-- the siblings an entry needs beside it to be valid, by container; `field`: the entry's name
local BASE = {
  theme = function() return { day = "manga-kami", night = "manga-yoru", at = { day = "07:00", night = "19:00" } } end,
  ["theme.at"] = function() return { day = "07:00", night = "19:00" } end,
  battery = function(field) return field == "low" and { critical = 0 } or { low = 100 } end,
  wibar = function() return { left = {}, center = {}, right = {} } end,
  ["cells[]"] = function(field) return { name = "x", command = field ~= "fn" and { "x" } or nil, fn = field == "fn" and fn or nil } end,
  ["line_rules[]"] = function() return { class = "x", line = "x" } end,
  ["client_rules[]"] = function() return { properties = {} } end,
  ["minimap.labels[]"] = function(field) return { class = field ~= "program" and "x" or nil, label = "x" } end,
  ["scratch.<name>"] = function() return { key = "t", cmd = "x" } end,
  ["keys.<id>"] = action,
  ["mode_keys.<mode>.<key>"] = action,
  ["modes.<name>"] = function() return { enter = "mod+y", keys = { p = action() } } end,
  ["modes.<name>.keys.<key>"] = action,
  ["wallpaper_images.panel"] = function() return { dir = "/x" } end,
  ["wallpaper_images.full"] = function() return { dir = "/x" } end,
}

local function build(label, value)
  local list = label:match("^(.*)%[%]$")
  if list then return build(list, { value }) end
  local container, name = label:match("^(.*)%.([^.]+)$")
  if not container then return { [label] = value } end
  local t = BASE[container] and BASE[container](name) or {}
  t[SAMPLE[name] or name] = value
  return build(container, t)
end

-- nil if vimado takes the config, else its error. vimado AI checks its own table.
local function check(cfg)
  if cfg.ai ~= nil and type(cfg.ai) == "table" then return ai_config.validate(ai_config.merge(cfg.ai)) end
  return settings.validate(cfg, settings.merge(defaults, cfg))
end

local function accepts(label, v)
  local err = check(build(label, v))
  assert.is_nil(err, ("%s = %s should be accepted: %s"):format(label, tostring(v), tostring(err)))
end
local function rejects(label, v, why)
  assert.is_not_nil(check(build(label, v)), ("%s = %s should be rejected (%s)"):format(label, tostring(v), why))
end

local function each_node(visit)
  local function walk(n, parent)
    visit(n, parent)
    for _, c in ipairs(n.children) do walk(c, n) end
  end
  for _, n in ipairs(ref.nodes()) do walk(n, nil) end
end

-- the names in `have` and not in `want`
local function missing(want, have)
  local out = {}
  for k in pairs(have) do if want[k] == nil then out[#out + 1] = tostring(k) end end
  table.sort(out)
  return table.concat(out, ", ")
end

-- values vimado lets through without a word, though the entry doesn't promise them: a check that
-- only knows the field's name, and `false` read as "not set". label -> Lua type (or "false") -> true
local LENIENT = {
  ["modes.<name>.keys.<key>.exit"] = { number = true, string = true, ["function"] = true, table = true },
  ["notifications.rules"] = { ["false"] = true },
  ["notifications.template"] = { ["false"] = true },
  -- `false` drops the image (settings.lua DROPPABLE), as the knob's text says
  ["wallpaper_images.panel"] = { ["false"] = true },
  ["wallpaper_images.full"] = { ["false"] = true },
}

-- vimado AI's own check names no unknown keys and few types
local function is_ai(n) return n.label:match("^ai%.") ~= nil end

describe("knobs", function()
  it("has an entry per top-level knob and a knob per entry", function()
    local known = settings.merge(defaults, settings.OPTIONAL)
    assert.are.equal("", missing(ref.KNOBS, known), "knobs without an entry in vimado/knobs.lua")
    assert.are.equal("", missing(known, ref.KNOBS), "entries in vimado/knobs.lua without a knob")
  end)

  it("has an entry per nested key and a key per nested entry", function()
    each_node(function(n)
      local e, have = n.entry, {}
      for _, c in ipairs(n.children) do have[c.name] = true end
      local set = ref.accepts(n)
      local takes_table = false
      for _, t in ipairs(n.types) do takes_table = takes_table or t == "table" end
      if takes_table and n.label ~= "ai" then
        assert.is_truthy(set or e.free, n.label .. " takes a table: give it keys, names or free")
      end
      if #n.children > 0 and not is_ai(n) and n.label ~= "ai" then
        assert.is_truthy(set, n.label .. " has fields but no key set to hold them to")
      end
      if not set or is_ai(n) then return end
      assert.are.equal("", missing(set, have), n.label .. ": entries vimado has no key for")
      -- `names` lists the keys itself, so its fields may be some of them
      if not e.names or e.keys then
        if not e.free or #n.children > 0 then
          assert.are.equal("", missing(have, set), n.label .. ": keys without an entry")
        end
      end
    end)
  end)

  it("has an entry per vimado AI option that has a default", function()
    local function names(n)
      local out = {}
      for _, c in ipairs(n.children) do out[c.name] = c end
      return out
    end
    local ai
    each_node(function(n) if n.label == "ai" then ai = n end end)
    local top = names(ai)
    assert.are.equal("", missing(top, ai_config.defaults))
    assert.are.equal("", missing(names(top.ollama), ai_config.defaults.ollama))
    assert.are.equal("", missing(names(top.widget), ai_config.defaults.widget))
    -- read by the code without a default, so nothing else knows them
    assert.are.equal("spec_path", missing(ai_config.defaults, top))
    assert.are.equal("prompt", missing(ai_config.defaults.widget, names(top.widget)))
  end)

  it("names keys only where vimado refuses others", function()
    each_node(function(n)
      if ref.accepts(n) and not n.entry.free and n.label ~= "ai" and not is_ai(n) then
        local container = n.label
        if n.types[1] == "list" then container = container .. "[]" end
        if n.entry.map then container = container .. "." .. n.entry.map end
        -- a mode's key names are free, its action's fields aren't
        rejects(container .. ".zzz", "zzz", "unknown key")
      end
    end)
  end)

  it("names every type vimado takes, and only those", function()
    local values = { boolean = { true, false }, number = { 7 }, string = { "zzz" }, table = { {} }, ["function"] = { fn } }
    each_node(function(n)
      if is_ai(n) then return end
      local named, only_false = {}, false
      for _, t in ipairs(n.types) do
        named[ref.LUA_TYPES[t]] = true
        only_false = only_false or t == "false"
      end
      for lua_type, samples in pairs(values) do
        for _, v in ipairs(samples) do
          local lenient = LENIENT[n.label] or {}
          if lenient[lua_type] or lenient[tostring(v)] then
            accepts(n.label, v) -- else the exception above is stale
          elseif not named[lua_type] then
            rejects(n.label, v, "a " .. lua_type)
          end
        end
      end
      if only_false then
        rejects(n.label, true, "only false"); accepts(n.label, false)
      elseif named.boolean then
        accepts(n.label, true); accepts(n.label, false)
      end
      if named["function"] then accepts(n.label, fn) end
    end)
  end)

  it("lists the values vimado takes, and only those", function()
    -- the bar's tab row sits in the middle only, as its entry says
    local elsewhere = { ["wibar.left"] = "tasks", ["wibar.right"] = "tasks" }
    each_node(function(n)
      if n.entry.values then
        for _, v in ipairs(ref.names(n.entry.values)) do accepts(n.label, v) end
        rejects(n.label, "zzz", "not a listed value")
      end
      if n.entry.items then
        for _, v in ipairs(ref.names(n.entry.items)) do
          if elsewhere[n.label] == v then rejects(n.label, { v }, "center only") else accepts(n.label, { v }) end
        end
        rejects(n.label, { "zzz" }, "not a listed item")
      end
    end)
  end)

  it("gives the bounds vimado checks", function()
    each_node(function(n)
      local whole = n.types[1] == "whole number"
      local step = (whole or (n.max or n.min or 0) > 1) and 1 or 0.01
      if n.min then accepts(n.label, n.min); rejects(n.label, n.min - step, "under the minimum") end
      if n.max then accepts(n.label, n.max); rejects(n.label, n.max + step, "over the maximum") end
      if whole then rejects(n.label, (n.min or 1) + 0.5, "not whole") end
    end)
  end)

  it("says a required key is required, and an unset one isn't", function()
    each_node(function(n, parent)
      if not parent or is_ai(n) then return end
      local container = n.label:match("^(.*)%.[^.]+$")
      local full = BASE[container] and BASE[container](n.name) or {}
      if n.entry.required then
        full[n.name] = nil
        assert.is_not_nil(check(build(container, full)), n.label .. " isn't required")
      end
    end)
  end)

  -- defaults resolve() works out, so `unset` has to say them in words
  it("tells the computed defaults as resolve gives them", function()
    local cfg = settings.resolve({ modal = {}, ai = {} }, { root = "/r/" })
    assert.are.equal("Mod4+semicolon", cfg.modal.key)
    assert.are.same({ "Mod4", "g" }, cfg.ai.keybinding)
    local unset = {}
    each_node(function(n) unset[n.label] = n.entry.unset end)
    assert.are.equal("`modkey` + `semicolon`", unset["modal.key"])
    assert.are.equal('`{ modkey, "g" }`', unset["ai.keybinding"])
    assert.are.equal(("`$PAGER`, else `%s`"):format(require("vimado.help").DEFAULT_VIEWER), unset["docs.viewer"])
    assert.is_false(require("vimado.scratch").entry({ per_line = true }).sticky)
  end)
end)

-- docs/CONFIG.md as generated (check-config holds it to the generator), by entry
local function entries()
  local out, name = {}, nil
  for line in io.lines("docs/CONFIG.md") do
    local h = line:match("^### (.+)$")
    if h then name, out[h] = h, {}
    elseif line:match("^##? ") or line:match("^<!%-%-") then name = nil
    elseif name then table.insert(out[name], line) end
  end
  return out
end

describe("docs/CONFIG.md (#828)", function()
  it("writes an id list once per entry", function()
    for name, lines in pairs(entries()) do
      local seen = {}
      for _, line in ipairs(lines) do
        -- runs of code spans: `"a"`, `"b"` or `a` (boolean), `b`
        local text = line:gsub(" %(%a+%)", "")
        for run in text:gmatch("`[^`]*`[^|.:{]*") do
          local ids = {}
          for id in run:gmatch("`([^`]*)`,? ?") do ids[#ids + 1] = id end
          if #ids > 1 and run:match("^`[^`]*`, `") then
            table.sort(ids)
            local key = table.concat(ids, " ")
            assert.is_nil(seen[key], name .. " repeats: " .. key)
            seen[key] = true
          end
        end
      end
    end
  end)

  it("has a row per client_rules property", function()
    local text = table.concat(entries().client_rules, "\n")
    for k in pairs(require("vimado.client_rules").PROPERTIES) do
      assert.is_truthy(text:find("| `[].properties." .. k .. "` |", 1, true), k)
    end
  end)

  it("names a guide link after its doc's title and a heading there", function()
    local docs = {}
    local function of(doc)
      if not docs[doc] then
        local d = { headings = {} }
        for line in io.lines("docs/" .. doc) do
          d.title = d.title or line:match("^#%s+(.-)%s*$")
          local h = line:match("^##+%s+(.-)%s*$")
          if h then d.headings[h] = true end
        end
        docs[doc] = d
      end
      return docs[doc]
    end
    for name, lines in pairs(entries()) do
      for _, line in ipairs(lines) do
        local text, doc = line:match("^%- Guide: %[(.+)%]%(([%w_]+%.md)#")
        if text then
          local d = of(doc)
          local prefix = d.title .. ": "
          local ok = text == d.title or (text:sub(1, #prefix) == prefix and d.headings[text:sub(#prefix + 1)])
          assert.is_truthy(ok, name .. ": " .. text .. " isn't " .. doc .. "'s title and a heading")
        end
      end
    end
  end)
end)

describe("knobref", function()
  it("resolves pointers and raises on one to nothing", function()
    assert.are.equal(require("vimado.zen").SCOPES, ref.resolve("vimado.zen#SCOPES"))
    assert.are.equal(60, ref.resolve("vimado.wallrotate#DEFAULTS.interval"))
    assert.is_false(ref.resolve("vimado.scratch#DEFAULTS.per_line"))
    assert.are.equal("plain", ref.resolve("plain"))
    assert.has_error(function() ref.resolve("vimado.zen#NOPE") end, "knobs: vimado.zen#NOPE points at nothing")
  end)
  it("names a list in order, a set sorted", function()
    assert.are.same({ "normal", "touch", "tv" }, ref.names("vimado.density#NAMES"))
    assert.are.same({ "global", "line" }, ref.names("vimado.zen#SCOPES"))
    assert.are.equal("terminal", ref.names("vimado.launchroles#ROLES")[1])
  end)
end)
