local scratch = require("vimado.scratch")

describe("scratch (#287)", function()
  describe("check", function()
    it("takes valid entries", function()
      assert.is_nil(scratch.check({}))
      assert.is_nil(scratch.check({
        term = { key = "t", cmd = "kitty --class vimado-term", class = "vimado-term", placement = "top",
                 width = 1, height = 0.4, sticky = true, ontop = true, opacity = 0.9 },
        line = { key = "l", cmd = "kitty -e tmux new -A -s vimado-%line", per_line = true, width = 900 },
      }))
    end)

    it("names the bad field", function()
      assert.are.equal("'scratch.t' must be a table", scratch.check({ t = "kitty" }))
      assert.are.equal("'scratch.t': unknown field 'size'", scratch.check({ t = { key = "t", cmd = "x", size = 1 } }))
      assert.are.equal("'scratch.t.width' must be a number",
        scratch.check({ t = { key = "t", cmd = "x", width = "half" } }))
      assert.are.equal("'scratch.t.key' must be one character", scratch.check({ t = { key = "tt", cmd = "x" } }))
      assert.are.equal("'scratch.t.key' must be one character", scratch.check({ t = { cmd = "x" } }))
      assert.are.equal("'scratch.t.cmd' must be a command", scratch.check({ t = { key = "t", cmd = " " } }))
      assert.are.equal("'scratch.t.placement' must be one of: bottom, center, top",
        scratch.check({ t = { key = "t", cmd = "x", placement = "left" } }))
      assert.are.equal("'scratch.t.height' must be > 0", scratch.check({ t = { key = "t", cmd = "x", height = 0 } }))
      assert.are.equal("'scratch.t.opacity' must be in (0, 1]",
        scratch.check({ t = { key = "t", cmd = "x", opacity = 1.5 } }))
      assert.are.equal("'scratch.a b': a name is letters, digits, _ or -",
        scratch.check({ ["a b"] = { key = "t", cmd = "x" } }))
    end)

    it("rejects two entries on one key", function()
      assert.are.equal("'scratch.a' and 'scratch.b' both use the key t",
        scratch.check({ a = { key = "t", cmd = "x" }, b = { key = "t", cmd = "y" } }))
    end)
  end)

  it("fills defaults and sorts entries by key", function()
    local list = scratch.entries({ z = { key = "b", cmd = "x" }, a = { key = "c", cmd = "y", placement = "center" } })
    assert.are.same({ "z", "a" }, { list[1].name, list[2].name })
    assert.are.equal("top", list[1].entry.placement)
    assert.are.equal("center", list[2].entry.placement)
    assert.is_true(list[1].entry.sticky)
  end)

  it("keeps per_line instances on their line unless sticky is set", function()
    assert.is_false(scratch.entry({ key = "l", cmd = "x", per_line = true }).sticky)
    assert.is_true(scratch.entry({ key = "l", cmd = "x", per_line = true, sticky = true }).sticky)
  end)

  describe("label, instance key, command", function()
    it("uses the title when renamed, else the number, as one safe word", function()
      assert.are.equal("3", scratch.label(3, nil))
      assert.are.equal("3", scratch.label(3, ""))
      assert.are.equal("web", scratch.label(1, "web"))
      assert.are.equal("my-notes", scratch.label(2, "my notes"))
      assert.are.equal("a-b", scratch.label(2, "a.b:"))
      assert.are.equal("4", scratch.label(4, "::"))
    end)

    it("keys per_line instances by the label", function()
      assert.are.equal("term", scratch.instance_key("term", { per_line = false }, "2"))
      assert.are.equal("line@2", scratch.instance_key("line", { per_line = true }, "2"))
      assert.are.equal("line@web", scratch.instance_key("line", { per_line = true }, "web"))
    end)

    it("expands %line", function()
      assert.are.equal("tmux new -A -s vimado-web",
        scratch.command({ cmd = "tmux new -A -s vimado-%line" }, "web"))
      assert.are.equal("kitty", scratch.command({ cmd = "kitty" }, "1"))
      assert.are.equal("a 50% b", scratch.command({ cmd = "a 50% b" }, "1"))
    end)
  end)

  describe("claims", function()
    local e = { key = "t", cmd = "kitty" }
    it("claims the spawned pid, a child of it, or its startup id", function()
      assert.is_true(scratch.claims(e, { pid = 10 }, { pid = 10 }))
      assert.is_true(scratch.claims(e, { pid = 10 }, { pid = 12, ancestors = { 11, 10 } }))
      assert.is_true(scratch.claims(e, { snid = "s1" }, { startup_id = "s1" }))
      assert.is_false(scratch.claims(e, { pid = 10 }, { pid = 99, class = "kitty" }))
    end)

    it("falls back to class / instance for apps that hand off", function()
      local c = { key = "t", cmd = "x", class = "vimado-term" }
      assert.is_true(scratch.claims(c, { pid = 10 }, { pid = 99, class = "vimado-term" }))
      assert.is_false(scratch.claims(c, { pid = 10 }, { pid = 99, class = "kitty" }))
      local ci = { key = "t", cmd = "x", class = "kitty", instance = "notes" }
      assert.is_true(scratch.claims(ci, {}, { class = "kitty", instance = "notes" }))
      assert.is_false(scratch.claims(ci, {}, { class = "kitty", instance = "term" }))
    end)

    it("claims nothing without a pid, startup id or class", function()
      assert.is_false(scratch.claims(e, {}, { pid = 1 }))
    end)
  end)

  describe("hide_on_unfocus (#459)", function()
    local e = scratch.entry({ key = "t", cmd = "x" })
    local s1, s2 = {}, {}

    it("is a boolean field, on by default", function()
      assert.is_true(e.hide_on_unfocus)
      assert.is_false(scratch.entry({ key = "t", cmd = "x", hide_on_unfocus = false }).hide_on_unfocus)
      assert.is_true(scratch.entry({ key = "l", cmd = "x", per_line = true }).hide_on_unfocus)
      assert.is_nil(scratch.check({ t = { key = "t", cmd = "x", hide_on_unfocus = false } }))
      assert.are.equal("'scratch.t.hide_on_unfocus' must be a boolean",
        scratch.check({ t = { key = "t", cmd = "x", hide_on_unfocus = 1 } }))
    end)

    it("hides when another client is focused, on any screen without a mode", function()
      local c = { screen = s1 }
      assert.is_true(scratch.hides(e, c, { screen = s1 }, false))
      assert.is_true(scratch.hides(e, c, { screen = s2 }, false))
      assert.is_true(scratch.hides(e, c, { screen = s1 }, true))
      assert.is_false(scratch.hides(scratch.entry({ key = "t", cmd = "x", hide_on_unfocus = false }),
        c, { screen = s1 }, false))
    end)

    it("stays for itself, no client, and another screen while a mode holds", function()
      local c = { screen = s1 }
      assert.is_false(scratch.hides(e, c, c, false))
      assert.is_false(scratch.hides(e, c, nil, false))
      assert.is_false(scratch.hides(e, c, { screen = s2 }, true))
    end)

    it("stays for its own transients, nested too", function()
      local c = { screen = s1 }
      local dialog = { screen = s1, transient_for = c }
      assert.is_false(scratch.hides(e, c, dialog, false))
      assert.is_false(scratch.hides(e, c, { screen = s1, transient_for = dialog }, false))
      assert.is_true(scratch.hides(e, c, { screen = s1, transient_for = { screen = s1 } }, false))
    end)

    it("leaves a hidden or minimized one alone", function()
      assert.is_false(scratch.hides(e, { screen = s1, hidden = true }, { screen = s1 }, false))
      assert.is_false(scratch.hides(e, { screen = s1, minimized = true }, { screen = s1 }, false))
    end)
  end)

  describe("geometry", function()
    local wa = { x = 0, y = 20, width = 1000, height = 800 }
    it("places top / center / bottom, centred horizontally", function()
      local top = scratch.geometry(scratch.entry({ key = "t", cmd = "x", width = 0.5, height = 0.25 }), wa)
      assert.are.same({ x = 250, y = 20, width = 500, height = 200 }, top)
      local mid = scratch.geometry(scratch.entry({ key = "t", cmd = "x", placement = "center", width = 0.5,
                                                   height = 0.5 }), wa)
      assert.are.same({ x = 250, y = 220, width = 500, height = 400 }, mid)
      local bot = scratch.geometry(scratch.entry({ key = "t", cmd = "x", placement = "bottom", height = 0.25 }), wa)
      assert.are.same({ x = 0, y = 620, width = 1000, height = 200 }, bot)
    end)

    it("takes px above 1, scaled, clamped to the workarea", function()
      local g = scratch.geometry(scratch.entry({ key = "t", cmd = "x", width = 300, height = 2000 }), wa,
        function(v) return v * 2 end)
      assert.are.same({ x = 200, y = 20, width = 600, height = 800 }, g)
    end)

    it("keeps the outer size with borders", function()
      local g = scratch.geometry(scratch.entry({ key = "t", cmd = "x", width = 0.5, height = 0.25 }), wa, nil, 2)
      assert.are.same({ x = 250, y = 20, width = 496, height = 196 }, g)
    end)
  end)

  it("toggles: spawn, show, hide", function()
    assert.are.equal("spawn", scratch.action(nil))
    assert.are.equal("show", scratch.action({ visible = false }))
    assert.are.equal("show", scratch.action({ visible = true, focused = false, here = true }))
    assert.are.equal("show", scratch.action({ visible = true, focused = true, here = false }))
    assert.are.equal("hide", scratch.action({ visible = true, focused = true, here = true }))
  end)
end)
