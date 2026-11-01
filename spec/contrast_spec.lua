local contrast = require("vimado.contrast")
local tokens = require("vimado.tokens")

describe("vimado.contrast", function()
  it("computes WCAG 2.x ratios", function()
    assert.are.equal(21, contrast.ratio("#000000", "#ffffff"))
    assert.are.equal(1, contrast.ratio("#777777", "#777777"))
    -- symmetric
    assert.are.equal(contrast.ratio("#123456", "#fedcba"), contrast.ratio("#fedcba", "#123456"))
    assert.is_nil(contrast.ratio("rgba(0,0,0,.5)", "#ffffff"))
  end)

  it("flags AA on the unrounded ratio", function()
    -- #018580 on white is 4.4987:1: shown as 4.5, but it fails AA
    local row = contrast.report({ wibar_fg = "#018580", wibar_bg = "#ffffff" })[1]
    assert.are.same({ 4.5, false, true }, { row.ratio, row.aa, row.aa_large })
  end)

  it("lists the painted pairs first, then the tokens' X_fg -> X_bg | X pairs", function()
    local got = {}
    for _, p in ipairs(contrast.pairs({ wibar_fg = "#000000", wibar_bg = "#ffffff",
      accent_fg = "#000000", accent = "#ffffff", ctl_fg = "#000000",
      fg_1 = "#111111", bg = "#eeeeee" })) do
      got[#got + 1] = table.concat({ p[1], p[2], p[3] }, "/")
    end
    assert.are.same({ "fg_1/bg/painted", "wibar_fg/wibar_bg/painted", "bg/fg_1/painted",
      "accent_fg/accent/tokens" }, got)
  end)

  it("checks urgent tags as painted: red on red washed over bg", function()
    local t = tokens.themes["manga-kami"]
    local palette = require("vimado.palette")
    local row
    for _, r in ipairs(contrast.report(t)) do
      if r.fg == "ansi_red" then row = r end
    end
    assert.are.equal("soft(ansi_red)", row.bg)
    assert.are.equal(palette.blend(t.ansi_red, t.bg, palette.SOFT), row.bg_color)
    assert.are.equal("wibar, sidebar: urgent tag", row.where)
  end)

  it("names only roles the tokens have", function()
    for id, t in pairs(tokens.themes) do
      for _, p in ipairs(contrast.PAINTED) do
        for _, role in ipairs{ p[1], (p[2]:gsub("^soft%((.+)%)$", "%1")) } do
          assert.is_string(t[role], id .. ": " .. role)
        end
      end
    end
  end)

  it("reports every pair of a real theme with AA flags", function()
    local rows = contrast.report(tokens.themes["manga-kami"])
    assert.is_true(#rows >= 15)
    for _, r in ipairs(rows) do
      assert.is_string(r.fg)
      assert.is_true(r.ratio >= 1 and r.ratio <= 21)
    end
    -- worst first, so the problems lead
    for i = 2, #rows do assert.is_true(rows[i - 1].ratio <= rows[i].ratio) end
  end)
end)
