-- config.example.lua (install.sh seeds it as the user config): every commented
-- example must still load, so it can't drift from the knobs and the keymap
local bindings = require("vimado.bindings")
local defaults = require("vimado.defaults")
local normal = require("vimado.modes.normal")
local settings = require("vimado.settings")

local PATH = "config.example.lua"
local IGNORE = { "Lock", "Mod2" }

-- every line inside `return {` ... `}` is one commented `knob = value,`;
-- anything else fails here rather than going unchecked
local function examples()
  local out, inside, n = {}, false, 0
  for line in io.lines(PATH) do
    n = n + 1
    if line == "return {" then
      inside = true
    elseif line == "}" then
      inside = false
    elseif inside then
      local code = line:match("^  %-%- ([%a_]+%s*=.+)$")
      assert(code, ("%s:%d: not a one-line commented example"):format(PATH, n))
      local chunk = assert(load("return {" .. code .. "\n}", ("%s:%d"):format(PATH, n)))
      out[#out + 1] = { line = n, over = chunk() }
    end
  end
  return out
end

-- the `keys` knob as vimado/init.lua binds it -> every warning
local function key_warnings(keys, modal_on)
  local nop = setmetatable({}, { __index = function() return function() end end })
  local kt = normal.keytable(nop)
  local media = require("vimado.mediamode").keytable(nop)
  local follow = { client = require("vimado.clientmode").keytable(nop), media = media }
  local user_paths, ids, warnings = bindings.user_paths(kt, keys, follow)
  local paths = normal.globals()
  for _, p in ipairs(user_paths) do paths[#paths + 1] = p end
  for _, p in ipairs(bindings.user_actions(keys, function() end)) do paths[#paths + 1] = p end
  local _, more = bindings.derive(bindings.entries(kt, paths, { { media, "media" } }),
    { modkey = defaults.modkey, ignore = IGNORE, modal = modal_on, keys = ids })
  for _, w in ipairs(more) do warnings[#warnings + 1] = w end
  return warnings
end

describe("config.example.lua", function()
  it("changes nothing as shipped", function()
    assert.are.same({}, dofile(PATH))
  end)

  it("has only examples that validate", function()
    local list = examples()
    assert.is_true(#list > 0)
    for _, e in ipairs(list) do
      assert.is_nil(settings.validate(e.over, settings.merge(defaults, e.over)), PATH .. ":" .. e.line)
    end
  end)

  it("has keys examples that bind without warnings", function()
    local seen = 0
    for _, e in ipairs(examples()) do
      if e.over.keys then
        seen = seen + 1
        for _, modal_on in ipairs({ true, false }) do
          assert.are.same({}, key_warnings(e.over.keys, modal_on), PATH .. ":" .. e.line)
        end
      end
    end
    assert.is_true(seen > 0)
  end)

  it("has mode_keys examples that merge without a clash (#288)", function()
    local nop = setmetatable({}, { __index = function() return function() end end })
    local kts = { normal = normal.keytable(nop), media = require("vimado.mediamode").keytable(nop),
                  client = require("vimado.clientmode").keytable(nop) }
    local seen = 0
    for _, e in ipairs(examples()) do
      for mode, frag in pairs(e.over.mode_keys or {}) do
        seen = seen + 1
        assert.are.same({}, bindings.user_merge(kts[mode], frag, mode, function() end,
          { Escape = true, ["?"] = true }), PATH .. ":" .. e.line)
      end
    end
    assert.is_true(seen > 0)
  end)
end)
