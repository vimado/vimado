local gen = dofile("bin/gen-tokens.lua")

-- a two-theme fixture shaped like tokens.json's color.tokens
local function tok(name, a, b) return { name = name, value = { a = a, b = b } } end
local TOKENS = {
  tok("bg",       "#efe7d2", "#000000"),
  tok("ansi-red", "#c43d2e", "#ff0000"),
  tok("accent",   "{ansi-red}", "{ansi-red}"),
  tok("tag-num",  "{accent}", "#ffffff"),
  tok("soft",     "rgba(196, 61, 46, 0.18)", "rgba(255, 0, 0, 0.5)"),
  tok("grain",    "#ffffff00", "rgba(0, 0, 0, 0)"),
}

describe("gen-tokens", function()
  it("passes plain hex through", function()
    assert.are.equal("#c43d2e", gen.resolve(TOKENS, "a")["ansi-red"])
  end)

  it("resolves direct and chained aliases per theme", function()
    local a, b = gen.resolve(TOKENS, "a"), gen.resolve(TOKENS, "b")
    assert.are.equal("#c43d2e", a.accent)
    assert.are.equal("#c43d2e", a["tag-num"])
    assert.are.equal("#ff0000", b.accent)
    assert.are.equal("#ffffff", b["tag-num"])
  end)

  it("blends rgba and #rrggbbaa washes over the theme's bg", function()
    local a, b = gen.resolve(TOKENS, "a"), gen.resolve(TOKENS, "b")
    assert.are.equal("#e7c8b4", a.soft)  -- what palette.blend gives for ansi_soft.red
    assert.are.equal("#800000", b.soft)
    assert.are.equal("#efe7d2", a.grain)
    assert.are.equal("#000000", b.grain)
  end)

  it("keeps translucent tokens' rgba, through refs, so others can re-blend", function()
    local refs = { tok("bg", "#000000", "#000000"), tok("soft", "rgba(255, 0, 0, 0.5)", "#ff0000"),
      tok("tag-bg", "{soft}", "{soft}") }
    local _, ra = gen.resolve(refs, "a")
    local _, rb = gen.resolve(refs, "b")
    assert.are.same({ 255, 0, 0, 0.5 }, ra.soft)
    assert.are.same({ 255, 0, 0, 0.5 }, ra["tag-bg"])
    assert.is_nil(ra.bg)
    assert.are.same({}, rb)
  end)

  it("fails on an unknown ref", function()
    local bad = { tok("bg", "#000000", "#000000"), tok("x", "{nope}", "#000000") }
    assert.has_error(function() gen.resolve(bad, "a") end, "gen-tokens: a.x: unknown ref {nope}")
  end)

  it("fails on a ref cycle", function()
    local bad = { tok("bg", "#000000", "#000000"), tok("x", "{y}", "#000000"), tok("y", "{x}", "#000000") }
    assert.has_error(function() gen.resolve(bad, "a") end)
  end)

  it("fails on a value it can't parse", function()
    local bad = { tok("bg", "#000000", "#000000"), tok("x", "red", "#000000") }
    assert.has_error(function() gen.resolve(bad, "a") end)
  end)

  it("renders loadable Lua with snake_case keys", function()
    local src = gen.render({ color = { themes = { { id = "a", name = "A" } }, tokens = TOKENS } })
    local t = assert(load(src))()
    assert.are.equal("A", t.themes.a.name)
    assert.are.equal("#c43d2e", t.themes.a.tag_num)
    assert.are.same({ 196, 61, 46, 0.18 }, t.rgba.a.soft)
    assert.is_nil(t.rgba.a.bg)
  end)
end)
