-- vimado AI's chat key as a normal-mode part (#213)
local modal = require("vimado.modal")
local bindings = require("vimado.bindings")
local normal = require("vimado.modes.normal")
local config = require("vimado.config")

describe("normal mode ai part", function()
  local saved_ai, calls, cmd
  local IGNORE = { "Lock", "Mod2" }

  before_each(function()
    saved_ai = config.ai
    calls = {}
    cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
  end)
  after_each(function() config.ai = saved_ai end)

  local function bound()
    local es = bindings.entries(normal.keytable(cmd), normal.globals(), {})
    return bindings.derive(es, { modal = true, modkey = "Mod4", ignore = IGNORE })
  end
  local function find(list, combo)
    for _, b in ipairs(list) do if b.combo == combo then return b end end
  end

  it("is a part of normal mode", function()
    local found = false
    for _, p in ipairs(normal.PARTS) do found = found or p == "vimado.modes.normal.ai" end
    assert.is_true(found)
  end)

  describe("without config.ai", function()
    before_each(function() config.ai = false end)

    it("adds no key and no global", function()
      local kt = normal.keytable(cmd)
      assert.is_nil(kt.g.a)
      for _, g in ipairs(normal.globals()) do assert.is_not.equal("vimado ai", g.group) end
    end)

    it("leaves mod+g to the g prefix", function()
      local b = find(bound(), "Mod4+g")
      assert.are.equal("go keys", b.description)
      assert.are.equal("modal", b.group)
    end)
  end)

  describe("with config.ai", function()
    before_each(function() config.ai = { keybinding = { "Mod4", "g" } } end)

    it("binds ga to toggle the chat, leaving the mode", function()
      local kt = normal.keytable(cmd)
      local st, acts = modal.feed_keys(modal.start(kt, { name = "normal" }), { "g", "a" })
      assert.is_false(st.active)
      for _, a in ipairs(acts) do if a.kind == "run" then a.fn(a.ctx) end end
      assert.are.same({ { "ai_toggle" } }, calls)
    end)

    it("keeps the other g keys", function()
      local kt = normal.keytable(cmd)
      assert.is_table(kt.g.t)
      assert.is_table(kt.g.g)
    end)

    it("derives mod+g for the chat, dropping the g prefix's", function()
      local list = bound()
      local b = find(list, "Mod4+g")
      assert.are.equal("Toggle vimado AI chat", b.description)
      assert.are.equal("vimado ai", b.group)
      assert.are.same({ "g", "a" }, b.keys)
      for _, x in ipairs(list) do assert.is_not.equal("go keys", x.description) end
    end)

    it("follows ai.keybinding: another combo keeps the g prefix's mod+g", function()
      config.ai = { keybinding = { "Mod4", "F1" } }
      local list = bound()
      assert.are.equal("Toggle vimado AI chat", find(list, "Mod4+F1").description)
      assert.are.equal("go keys", find(list, "Mod4+g").description)
    end)
  end)
end)
