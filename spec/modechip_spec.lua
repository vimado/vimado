local chip = require("vimado.modechip")

local role = { mode_normal = "#n", mode_visual = "#v", mode_client = "#c", mode_media = "#m", mode_pointer = "#p",
  fg_1 = "#fg1", fg_3 = "#fg3", wibar_fg = "#wfg", wibar_bg = "#wbg" }

describe("modechip.style", function()
  it("is the muted idle word without a mode", function()
    local n = chip.style(nil, "nahui", role)
    assert.are.same({ word = "Insert", name_fg = "#fg3", idle = true }, n)
    local m = chip.style({}, "manga", role)
    assert.are.same({ word = "insert", name_fg = "#fg3", idle = true }, m)
  end)
  it("nahui: fg-1 sentence-case word, fg-3 pending, the mode colour as the rule", function()
    local s = chip.style({ mode = "visual", mode_label = "visual", pending = "3g" }, "nahui", role)
    assert.are.same({ word = "Visual", pending = "3g", color = "#v", name_fg = "#fg1", pending_fg = "#fg3" }, s)
  end)
  it("manga: inverted chip, lowercase word, the mode colour as the rule", function()
    local s = chip.style({ mode = "media", mode_label = "media", pending = "" }, "manga", role)
    assert.are.equal("media", s.word)
    assert.is_nil(s.pending)
    assert.are.equal("#wfg", s.bg)
    assert.are.equal("#wbg", s.name_fg)
    assert.are.equal("#m", s.rule)
  end)
  it("takes each mode's token", function()
    for mode, col in pairs({ normal = "#n", visual = "#v", client = "#c", media = "#m", pointer = "#p" }) do
      assert.are.equal(col, chip.style({ mode = mode }, "nahui", role).color)
    end
  end)
  it("falls back to the mode name and normal's colour", function()
    local s = chip.style({ mode = "custom" }, "nahui", role)
    assert.are.equal("Custom", s.word)
    assert.are.equal("#n", s.color)
  end)
end)

describe("modechip.from_event", function()
  it("shows on enter and state, clears on exit", function()
    local info = { mode = "normal" }
    assert.are.equal(info, chip.from_event("enter", info))
    assert.are.equal(info, chip.from_event("state", info))
    assert.is_nil(chip.from_event("exit", { mode = "normal" }))
  end)
end)

-- #281: vim's "recording @a"
describe("modechip recording", function()
  it("follows the pending keys in a mode", function()
    assert.are.equal("3g rec @a",
      chip.style({ mode = "normal", pending = "3g", recording = "a" }, "nahui", role).pending)
    assert.are.equal("rec @a", chip.style({ mode = "normal", pending = "", recording = "a" }, "manga", role).pending)
  end)
  it("stands alone in insert, lowercase in both skins, in normal's colour", function()
    for _, skin in ipairs({ "nahui", "manga" }) do
      local s = chip.style({ recording = "q" }, skin, role)
      assert.are.equal("rec @q", s.word)
      assert.is_nil(s.pending)
      assert.are.equal("#n", s.color)
    end
  end)
  it("keeps the chip on a mode's exit while recording", function()
    assert.are.same({ recording = "a" }, chip.from_event("exit", { mode = "normal" }, "a"))
    assert.is_nil(chip.from_event("exit", { mode = "normal" }, nil))
  end)
end)

describe("modechip.words", function()
  it("writes each label as the skin does: sentence case on nahui, as is on manga", function()
    assert.are.same({ "Client", "Media", "Insert" }, chip.words({ "client", "media" }, "nahui"))
    assert.are.same({ "client", "media", "insert" }, chip.words({ "client", "media" }, "manga"))
  end)
end)
