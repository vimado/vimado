-- the tag leader `t` of normal mode (#218, after vivid's vivace/tag.moon)
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")
local tag = require("vimado.modes.normal.tag")

describe("normal mode tag leader", function()
  local calls, st, kt

  local function keys(...)
    for _, key in ipairs({ ... }) do
      local actions
      st, actions = modal.feed(st, {}, key, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then st = modal.record(st, a.fn(a.ctx)) end
      end
      if not st.active then st = modal.start(kt, { name = "normal" }) end
    end
  end

  before_each(function()
    calls = {}
    local cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    kt = normal.keytable(cmd)
    st = modal.start(kt, { name = "normal" })
  end)

  it("is a part of normal mode", function()
    local found = false
    for _, p in ipairs(normal.PARTS) do found = found or p == "vimado.modes.normal.tag" end
    assert.is_true(found)
    assert.are.equal("tag", kt.t.label)
  end)

  it("t l{letter} sets each of vivid's layouts, tile letters naming the master side", function()
    for letter in ("fahmuglrbt"):gmatch(".") do keys("t", "l", letter) end
    assert.are.same({
      { "tag_layout", "floating" }, { "tag_layout", "fair" }, { "tag_layout", "fair.horizontal" },
      { "tag_layout", "max" }, { "tag_layout", "max.fullscreen" }, { "tag_layout", "magnifier" },
      { "tag_layout", "tile" }, { "tag_layout", "tile.left" }, { "tag_layout", "tile.top" },
      { "tag_layout", "tile.bottom" },
    }, calls)
  end)

  it("t l c picks the scroll layout (#611)", function()
    keys("t", "l", "c")
    assert.are.same({ { "tag_layout", "scroll" } }, calls)
  end)

  it("t p starts or joins a paragraph; t a{letter} inks it (#229)", function()
    keys("t", "p", "t", "a", "b", "t", "a", "k")
    assert.are.same({ { "paragraph_toggle" }, { "paragraph_ink", "blue" }, { "paragraph_ink", "black" } }, calls)
    for _, e in ipairs(tag.INKS) do assert.is_string(kt.t.a[e[1]].label) end
  end)

  it("every layout letter is labelled", function()
    for letter in pairs(tag.LAYOUTS) do assert.is_string(kt.t.l[letter].label) end
  end)

  it("t / toggles the fill policy; t f is unbound (t l u is the fullscreen layout)", function()
    keys("t", "/")
    assert.are.same({ { "tag_fill_policy" } }, calls)
    assert.is_nil(kt.t.f)
  end)

  it("t g i / t g d step the gap, a count multiplies it", function()
    keys("t", "g", "i", "t", "g", "d", "3", "t", "g", "i")
    assert.are.same({ { "tag_gap", 1 }, { "tag_gap", -1 }, { "tag_gap", 3 } }, calls)
  end)

  it("t s moves the tag to the next screen, t o the other tags", function()
    keys("t", "s", "t", "o")
    assert.are.same({ { "tag_to_screen" }, { "tags_away" } }, calls)
  end)

  -- vivid's t d is dd, t x is dd + p, t u is visual V (ADR 0016: one key)
  it("leaves vivid's d, x and u unbound", function()
    for _, k in ipairs({ "d", "x", "u" }) do assert.is_nil(kt.t[k]) end
  end)

  it("g> / g< swap every tag with the next / previous screen", function()
    keys("g", ">", "g", "<")
    assert.are.same({ { "screen_swap", 1 }, { "screen_swap", -1 } }, calls)
  end)

  it("t c renames, t v pins the line (#219)", function()
    keys("t", "c", "t", "v")
    assert.are.same({ { "rename_line" }, { "pin_line" } }, calls)
  end)

  it("t i{n} moves the line to n, t i j / k by a count (#219)", function()
    keys("t", "i", "3", "t", "i", "j", "2", "t", "i", "k")
    assert.are.same({ { "line_move", "to", 3 }, { "line_move", "down", 1 }, { "line_move", "up", 2 } }, calls)
  end)

  it("t i t / z / b move the line to the top / middle / bottom (#230)", function()
    keys("t", "i", "t", "t", "i", "z", "t", "i", "b")
    assert.are.same({ { "line_move", "top" }, { "line_move", "middle" }, { "line_move", "bottom" } }, calls)
  end)

  it("t e c / n / w explode by class, name, client; t e e and t d stay unbound (#219)", function()
    keys("t", "e", "c", "t", "e", "n", "t", "e", "w")
    assert.are.same({ { "explode", "class" }, { "explode", "name" }, { "explode", "client" } }, calls)
    assert.is_nil(kt.t.e.e)
  end)
end)

