local clientprops = require("vimado.clientprops")

local MANGA = { master = "★", floating = "⧉", docked = "⊏", sticky = "▪", ontop = "⌃", maximized = "⤢",
                fullscreen = "⛶", frozen = "❄", marked = "✓", scratch = "≋", agent = "⇄" }
local IDS = { "master", "floating", "docked", "sticky", "ontop", "maximized", "fullscreen",
              "frozen", "marked", "scratch", "agent" }

local function ids(list)
  local r = {}
  for i, e in ipairs(list) do r[i] = e.id end
  return r
end

describe("clientprops", function()
  it("lists nothing for a plain client", function()
    assert.are.same({}, clientprops.list({}, "manga"))
    assert.are.same({}, clientprops.list({ floating = false }, "nahui"))
  end)

  for _, id in ipairs(IDS) do
    it("shows " .. id .. " alone, with its manga glyph", function()
      local l = clientprops.list({ [id] = true }, "manga")
      assert.are.equal(1, #l)
      assert.are.equal(id, l[1].id)
      assert.are.equal(MANGA[id], l[1].glyph)
      assert.is_nil(l[1].icon)
      assert.is_string(l[1].label)
    end)

    it("shows " .. id .. " alone, as a nahui icon", function()
      local l = clientprops.list({ [id] = true }, "nahui")
      assert.are.equal(1, #l)
      assert.are.equal(id, l[1].id)
      assert.are.equal(id, l[1].icon)
      assert.is_nil(l[1].glyph)
    end)
  end

  it("keeps the fixed order whatever the table order", function()
    local all = {}
    for _, id in ipairs(IDS) do all[id] = true end
    assert.are.same(IDS, ids(clientprops.list(all, "manga")))
    assert.are.same(IDS, ids(clientprops.list(all, "nahui")))
    assert.are.same({ "master", "sticky", "agent" },
      ids(clientprops.list({ agent = true, sticky = true, master = true }, "manga")))
  end)

  it("inks master with the accent and agent with agent, the rest secondary", function()
    local all = {}
    for _, id in ipairs(IDS) do all[id] = true end
    for _, e in ipairs(clientprops.list(all, "nahui")) do
      local want = ({ master = "accent", agent = "agent" })[e.id]
      assert.are.equal(want, e.ink, e.id)
    end
  end)

  it("labels in each skin's voice", function()
    assert.are.equal("on top", clientprops.list({ ontop = true }, "manga")[1].label)
    assert.are.equal("On top", clientprops.list({ ontop = true }, "nahui")[1].label)
  end)

  it("fails fast on an unknown skin or property", function()
    assert.has_error(function() clientprops.list({}, "sepia") end)
    assert.has_error(function() clientprops.list({ flaoting = true }, "manga") end)
  end)

  it("gives every ordered property a manga glyph", function()
    assert.are.same(IDS, clientprops.ORDER)
    local skin = require("vimado.skin")
    for _, id in ipairs(clientprops.ORDER) do assert.is_string(skin.prop_glyphs.manga[id], id) end
  end)
end)

describe("clientprops.state", function()
  it("is empty for a plain client", function()
    assert.are.same({}, clientprops.state({}, false))
  end)

  it("reads the client's fields", function()
    local c = { sticky = true, ontop = true, maximized = true, fullscreen = true,
                vimado_frozen = true, marked = true, vimado_scratch = "term", vimado_agent = true }
    assert.are.same({ "sticky", "ontop", "maximized", "fullscreen", "frozen", "marked", "scratch", "agent" },
      ids(clientprops.list(clientprops.state(c, false), "manga")))
  end)

  it("marks the tiled master, never a floating one", function()
    assert.are.same({ "master" }, ids(clientprops.list(clientprops.state({}, true), "manga")))
    assert.are.same({ "floating" },
      ids(clientprops.list(clientprops.state({ floating = true }, true), "manga")))
  end)

  it("shows no floating glyph on a maximized or fullscreen client (#321)", function()
    -- awful 4.3 reports c.floating true for both; their own glyph says it
    assert.are.same({ "maximized" },
      ids(clientprops.list(clientprops.state({ floating = true, maximized = true }, false), "manga")))
    assert.are.same({ "fullscreen" },
      ids(clientprops.list(clientprops.state({ floating = true, fullscreen = true }, false), "manga")))
  end)

  it("shows docked in place of floating on a docked client (#651)", function()
    -- docking floats the client (ADR 0028); vimado/docker.lua sets vimado_docked
    assert.are.same({ "docked", "ontop" },
      ids(clientprops.list(clientprops.state({ floating = true, vimado_docked = true, ontop = true }, false), "manga")))
    assert.are.same({ "docked" },
      ids(clientprops.list(clientprops.state({ floating = true, vimado_docked = true }, true), "nahui")))
  end)
end)
