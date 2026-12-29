local contrast = require("vimado.contrast")
local tokens = require("vimado.tokens")
local skin = require("vimado.skin")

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

  it("keeps a skin's painted pairs out of the other skin's report", function()
    local t = { danger = "#ff0000", wibar_bg = "#000000", wibar_fg = "#ffffff", tag_fg_empty = "#777777" }
    local function has(rows, fg, bg)
      for _, r in ipairs(rows) do if r[1] == fg and r[2] == bg then return true end end
      return false
    end
    assert.is_true(has(contrast.pairs(t, "nahui"), "danger", "wibar_bg"))
    assert.is_false(has(contrast.pairs(t, "manga"), "danger", "wibar_bg"))
    assert.is_true(has(contrast.pairs(t), "danger", "wibar_bg"))
  end)

  it("lists the painted pairs first, then the tokens' X_fg -> X_bg | X pairs", function()
    local got = {}
    for _, p in ipairs(contrast.pairs({ wibar_fg = "#000000", wibar_bg = "#ffffff",
      accent_fg = "#000000", accent = "#ffffff", ctl_fg = "#000000",
      fg_1 = "#111111", bg = "#eeeeee" }, "nahui")) do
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
        for _, side in ipairs{ p[1], p[2] } do
          local a, b = side:match("^mix%(([%w_]+),([%w_]+),%d+%)$")
          for _, role in ipairs(a and { a, b } or { (side:gsub("^soft%((.+)%)$", "%1")) }) do
            assert.is_string(t[role], id .. ": " .. role)
          end
        end
      end
    end
  end)

  it("checks mix(x,y,p) as x at p% over y", function()
    local palette = require("vimado.palette")
    local t = tokens.themes["nahui-paper"]
    local row
    for _, r in ipairs(contrast.report(t, "nahui")) do
      if r.fg == "mix(titlebar_fg,titlebar_bg,70)" then row = r end
    end
    assert.are.equal(palette.blend(t.titlebar_fg, t.titlebar_bg, 0.7), row.fg_color)
  end)

  it("leaves out painted pairs of another skin", function()
    local function has(rows, fg)
      for _, r in ipairs(rows) do if r.fg == fg then return true end end
      return false
    end
    local fg = "mix(titlebar_fg,titlebar_bg,70)"
    assert.is_false(has(contrast.report(tokens.themes["manga-kami"], "manga"), fg))
    assert.is_true(has(contrast.report(tokens.themes["nahui-midnight"], "nahui"), fg))
    -- no skin: every row, as the MCP inspect tool asks for
    assert.is_true(has(contrast.report(tokens.themes["manga-kami"]), fg))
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

-- #69: every painted/token pair of every theme must meet its WCAG level, bar
-- the pairs below. The list is a ratchet: a pair that fails and is not listed
-- is a regression; a listed pair that passes (fix it: delete the row) or got
-- worse than its recorded ratio also fails.
--
-- Level: AA (4.5) unless a pair is in AA_LARGE (3.0). Chrome text is 6-9pt
-- regular (palette.fonts, no bold on the primary family), so nothing counts as
-- "large text"; the only AA_LARGE case is a non-text glyph (WCAG 1.4.11, 3:1).
local AA_LARGE = {
  ["launch_fg/launch_bg"] = "the launcher mark is a single drawn ビ (gutterfoot.lua mark)",
  ["fg_3/wibar_bg"] = "the nahui agent cell while listening is a bare 1px ring, no text (wibar.lua agent_slot)",
  ["tag_fg_empty/wibar_bg"] = "the manga agent cell while listening is a single ⇄ glyph (wibar.lua agent_slot)",
}

local WHY = {
  EMPTY = "idle empty-tag numeral, dimmed on purpose (fg_4); small text, so a real AA failure",
  DIM = "idle/selected tag numeral dimmed on purpose (tag_fg_empty, fg_4) over the ink pill; small text",
  URGENT = "urgent tag: ansi_red over its own soft wash; small text",
  MINIMIZED = "minimized task dimmed on purpose (task_fg_minimized over surface_3); small text",
  NAHUI = "nahui reuses the manga fills/ink pairs in wibar/sidebar; nahui wibar rework is #32",
  TOKEN = "token pair declared by the design system, below AA at the source (tokens.json)",
  ALERT = "nahui alert toast title: danger on surface_4, below AA at the source (--wm-alert-title)",
  AGENT = "manga denied agent chip: kami pair below AA at the source (components/Agent), label bold",
  TITLEBAR = "nahui titlebar as the design draws it: fg-3 Mod+N key, path at .7 opacity; small text",
}

-- { theme, fg, bg, recorded ratio, why }, recorded ratio = the ratio today
local ALLOW = {
  { "manga-kami", "fg_4", "aux_bg", 2.75, "EMPTY" },
  { "manga-kami", "ansi_red", "soft(ansi_red)", 3.29, "URGENT" },
  { "manga-kami", "task_fg_minimized", "surface_3", 4.16, "MINIMIZED" },
  { "manga-kami", "accent_fg", "accent", 4.20, "TOKEN" },
  { "manga-kami", "clock_fg", "clock_bg", 4.20, "TOKEN" },
  { "manga-kami", "wibar_fg", "danger", 4.20, "AGENT" },
  { "manga-kuro", "fg_4", "aux_bg", 3.24, "EMPTY" },
  { "manga-sakura", "fg_4", "aux_bg", 3.07, "EMPTY" },
  { "manga-sakura", "task_fg_minimized", "surface_3", 3.94, "MINIMIZED" },
  { "manga-sakura", "ansi_red", "soft(ansi_red)", 4.15, "URGENT" },
  { "manga-shiro", "fg_4", "aux_bg", 3.23, "EMPTY" },
  { "manga-yami", "fg_4", "aux_bg", 3.24, "EMPTY" },
  { "manga-yami", "tag_fg_empty", "fg_1", 3.74, "DIM" },
  { "manga-yami", "fg_4", "fg_1", 4.25, "DIM" },
  { "manga-yoru", "fg_4", "aux_bg", 3.42, "EMPTY" },
  { "manga-yoru", "tag_fg_empty", "fg_1", 3.53, "DIM" },
  { "manga-yoru", "fg_4", "fg_1", 3.82, "DIM" },
  { "nahui-midnight", "surface_3", "aux_tag_bg_focus", 1.13, "NAHUI" },
  { "nahui-midnight", "task_fg_minimized", "surface_3", 1.50, "MINIMIZED" },
  { "nahui-midnight", "tag_fg_occupied", "fg_1", 1.87, "NAHUI" },
  { "nahui-midnight", "fg_4", "aux_bg", 2.04, "EMPTY" },
  { "nahui-midnight", "aux_label", "aux_bg", 4.10, "NAHUI" },
  { "nahui-midnight", "fg_3", "titlebar_bg", 4.10, "TITLEBAR" },
  { "nahui-midnight", "fg_3", "titlebar_bg_focus", 4.10, "TITLEBAR" },
  { "nahui-paper", "surface_3", "aux_tag_bg_focus", 1.01, "NAHUI" },
  { "nahui-paper", "task_fg_minimized", "surface_3", 1.76, "MINIMIZED" },
  { "nahui-paper", "fg_4", "aux_bg", 1.84, "EMPTY" },
  { "nahui-paper", "tag_fg_occupied", "fg_1", 2.27, "NAHUI" },
  { "nahui-paper", "aux_tag_fg_focus", "aux_tag_bg_focus", 3.17, "NAHUI" },
  { "nahui-paper", "menu_active_fg", "menu_active_bg", 3.17, "NAHUI" },
  { "nahui-paper", "tag_fg_focus", "tag_bg_focus", 3.17, "NAHUI" },
  { "nahui-paper", "fg_3", "titlebar_bg", 3.38, "TITLEBAR" },
  { "nahui-paper", "fg_3", "titlebar_bg_focus", 3.38, "TITLEBAR" },
  { "nahui-paper", "aux_label", "aux_bg", 3.38, "NAHUI" },
  { "nahui-midnight", "danger", "surface_4", 3.52, "ALERT" },
  { "nahui-paper", "mix(titlebar_fg,titlebar_bg,70)", "titlebar_bg", 3.41, "TITLEBAR" },
  { "nahui-paper", "accent_fg", "accent", 3.75, "NAHUI" },
  { "nahui-paper", "ansi_red", "soft(ansi_red)", 3.75, "URGENT" },
  { "nahui-paper", "primary_fg", "primary", 3.75, "NAHUI" },
  { "nahui-paper", "row_active_fg", "row_active_bg", 3.75, "NAHUI" },
  { "nahui-vivid", "surface_3", "aux_tag_bg_focus", 1.03, "NAHUI" },
  { "nahui-vivid", "tag_fg_occupied", "fg_1", 1.71, "NAHUI" },
  { "nahui-vivid", "task_fg_minimized", "surface_3", 2.50, "MINIMIZED" },
  { "nahui-vivid", "fg_4", "aux_bg", 2.79, "EMPTY" },
  { "nahui-vivid", "danger", "surface_4", 3.42, "ALERT" },
  { "nahui-vivid", "ansi_red", "soft(ansi_red)", 3.95, "URGENT" },
  { "nahui-vivid", "aux_tag_fg_focus", "aux_tag_bg_focus", 4.08, "NAHUI" },
  { "nahui-vivid", "menu_active_fg", "menu_active_bg", 4.08, "NAHUI" },
  { "nahui-vivid", "tag_fg_focus", "tag_bg_focus", 4.08, "NAHUI" },
  { "nahui-vivid-light", "surface_3", "aux_tag_bg_focus", 1.08, "NAHUI" },
  { "nahui-vivid-light", "fg_4", "aux_bg", 1.97, "EMPTY" },
  { "nahui-vivid-light", "task_fg_minimized", "surface_3", 2.09, "MINIMIZED" },
  { "nahui-vivid-light", "tag_fg_occupied", "fg_1", 2.71, "NAHUI" },
  { "nahui-vivid-light", "mix(titlebar_fg,titlebar_bg,70)", "titlebar_bg", 2.83, "TITLEBAR" },
  { "nahui-vivid-light", "ansi_red", "soft(ansi_red)", 3.92, "URGENT" },
  { "nahui-vivid-light", "aux_label", "aux_bg", 4.06, "NAHUI" },
  { "nahui-vivid-light", "fg_3", "titlebar_bg", 4.06, "TITLEBAR" },
  { "nahui-vivid-light", "fg_3", "titlebar_bg_focus", 4.06, "TITLEBAR" },
  { "nahui-vivid-light", "aux_tag_fg_focus", "aux_tag_bg_focus", 4.44, "NAHUI" },
  { "nahui-vivid-light", "menu_active_fg", "menu_active_bg", 4.44, "NAHUI" },
  { "nahui-vivid-light", "tag_fg_focus", "tag_bg_focus", 4.44, "NAHUI" },
  { "nahui-aero", "surface_3", "aux_tag_bg_focus", 1.03, "NAHUI" },
  { "nahui-aero", "tag_fg_occupied", "fg_1", 1.22, "NAHUI" },
  { "nahui-aero", "task_fg_minimized", "surface_3", 1.78, "MINIMIZED" },
  { "nahui-aero", "fg_4", "aux_bg", 1.90, "EMPTY" },
  { "nahui-aero", "mix(titlebar_fg,titlebar_bg,70)", "titlebar_bg", 3.81, "TITLEBAR" },
  { "nahui-aero", "mix(titlebar_fg_focus,titlebar_bg_focus,70)", "titlebar_bg_focus", 4.38, "TITLEBAR" },
  { "nahui-vaporwave", "surface_3", "aux_tag_bg_focus", 1.01, "NAHUI" },
  { "nahui-vaporwave", "tag_fg_occupied", "fg_1", 1.46, "NAHUI" },
  { "nahui-vaporwave", "task_fg_minimized", "surface_3", 2.48, "MINIMIZED" },
  { "nahui-vaporwave", "fg_4", "aux_bg", 2.93, "EMPTY" },
}

describe("token contrast, all themes (#69)", function()
  local allow = {}
  for _, a in ipairs(ALLOW) do
    assert(WHY[a[5]], "unknown reason " .. tostring(a[5]))
    allow[a[1] .. "|" .. a[2] .. "|" .. a[3]] = a
  end

  local function level(r) return AA_LARGE[r.fg .. "/" .. r.bg] and "aa_large" or "aa" end

  local ids = {}
  for id in pairs(tokens.themes) do ids[#ids + 1] = id end
  table.sort(ids)

  it("covers all 12 themes", function() assert.are.equal(12, #ids) end)

  for _, id in ipairs(ids) do
    it(id .. ": every pair meets its level or is allowlisted", function()
      local bad = {}
      for _, r in ipairs(contrast.report(tokens.themes[id], skin.of(id))) do
        local key = id .. "|" .. r.fg .. "|" .. r.bg
        local a = allow[key]
        local ok = r[level(r)]
        if a then
          if ok then
            bad[#bad + 1] = ("%s on %s passes now (%.2f): delete its ALLOW row"):format(r.fg, r.bg, r.ratio)
          elseif r.ratio < a[4] then
            bad[#bad + 1] = ("%s on %s got worse: %.2f < recorded %.2f"):format(r.fg, r.bg, r.ratio, a[4])
          end
        elseif not ok then
          bad[#bad + 1] = ("%s on %s %.2f fails %s (%s)"):format(r.fg, r.bg, r.ratio, level(r), r.where or r.source)
        end
      end
      assert.are.equal("", table.concat(bad, "\n"))
    end)
  end

  it("has no allowlist row for a pair that no longer exists", function()
    local stale = {}
    for _, a in ipairs(ALLOW) do
      local found = false
      for _, r in ipairs(contrast.report(tokens.themes[a[1]] or {}, skin.of(a[1]))) do
        if r.fg == a[2] and r.bg == a[3] then found = true end
      end
      if not found then stale[#stale + 1] = a[1] .. "|" .. a[2] .. "|" .. a[3] end
    end
    assert.are.equal("", table.concat(stale, "\n"))
  end)
end)

-- #490: the mark bubble and the marks list are text on surface_3. No theme may
-- allowlist these pairs, so they are checked apart from the ratchet above.
describe("mark bubble and marks list (#490)", function()
  for id, t in pairs(tokens.themes) do
    it(id .. ": text reaches 4.5:1 on surface_3", function()
      local rows = {}
      for _, r in ipairs(contrast.report(t, skin.of(id))) do rows[r.fg .. "/" .. r.bg] = r end
      for _, fg in ipairs({ "fg_1", "fg_2" }) do
        local r = rows[fg .. "/surface_3"]
        assert.is_table(r, fg .. " on surface_3 is not in contrast.PAINTED")
        assert.is_true(r.aa, ("%s %s on surface_3 is %.2f"):format(id, fg, r.ratio))
      end
    end)
  end
end)

-- nahui's raised surfaces (desk menu, toasts, power dialog, OSD): the main text
-- and the quieter fg-2, which must still read as the quieter one.
describe("text on nahui's surface-4", function()
  for id, t in pairs(tokens.themes) do
    if skin.of(id) == "nahui" then
      it(id .. ": fg-1 and fg-2 reach 4.5:1, fg-2 the dimmer", function()
        local rows = {}
        for _, r in ipairs(contrast.report(t, "nahui")) do rows[r.fg .. "/" .. r.bg] = r end
        local main, quiet = rows["fg_1/surface_4"], rows["fg_2/surface_4"]
        assert.is_true(main.aa and quiet.aa, ("%s %.2f %.2f"):format(id, main.ratio, quiet.ratio))
        assert.is_true(quiet.ratio < main.ratio)
      end)
    end
  end
end)

-- #158: the mode-* marks and task-mark are drawn as borders, rules and rings,
-- never as text, so they need 3:1 (WCAG 1.4.11) on surface_0 in every nahui theme.
describe("mode and task-mark tokens (#158)", function()
  local MARKS = { "mode_normal", "mode_visual", "mode_client", "mode_media", "mode_pointer", "task_mark" }
  local GAP = {}
  for id, t in pairs(tokens.themes) do
    if skin.of(id) == "nahui" then
      it(id .. ": marks reach 3:1 on surface_0", function()
        for _, role in ipairs(MARKS) do
          assert.is_string(t[role], role)
          local floor = GAP[id .. "|" .. role] or 3
          assert.is_true(contrast.ratio(t[role], t.surface_0) >= floor, id .. " " .. role)
        end
      end)
    end
  end

  it("ships the vivid themes with the skin from the id prefix", function()
    for _, id in ipairs{ "nahui-vivid", "nahui-vivid-light" } do
      assert.is_table(tokens.themes[id])
      assert.are.equal("nahui", skin.of(id))
      assert.is_string(tokens.themes[id].client_border_frozen)
    end
  end)
end)

-- #727: the solid mark badge (#705) is a task-mark fill with a task-mark-fg letter,
-- on the gutter (aux_bg, its 1px halo) and the titlebar (surface_0) in every
-- theme, and the bar (wibar_bg) on nahui: fill 3:1 on each ground (non-text),
-- letter 4.5:1 on the fill. manga's bar is inverted and takes no hue at 3:1
-- (as the mode edge, #518): not asserted here.
describe("mark badge (#727)", function()
  for id, t in pairs(tokens.themes) do
    it(id .. ": badge fill reaches 3:1, its letter 4.5:1", function()
      local grounds = { "aux_bg", "surface_0" }
      if skin.of(id) == "nahui" then grounds[#grounds + 1] = "wibar_bg" end
      for _, g in ipairs(grounds) do
        local r = contrast.ratio(t.task_mark, t[g])
        assert.is_true(r >= 3, ("%s task_mark on %s is %.2f"):format(id, g, r))
      end
      local r = contrast.ratio(t.task_mark_fg, t.task_mark)
      assert.is_true(r >= 4.5, ("%s task_mark_fg on task_mark is %.2f"):format(id, r))
    end)
  end
end)

-- #518: the mode edge is a mark on the bar ground (wibar_bg), never under text
-- (the gradient is solid for 12% and gone by 20% of the height; the manga rule
-- is the bottom 3px). nahui reaches 3:1 in every theme. manga's bar takes no hue
-- at 3:1 (Bar, Modal cards): the chip names the mode, so the rule is recorded
-- at the floors below as known gaps, not raised.
describe("mode edge on the bar (#518)", function()
  local MODES = { "mode_normal", "mode_visual", "mode_client", "mode_media", "mode_pointer" }
  local GAP = { ["manga-kami"] = 3, ["manga-shiro"] = 2.6, ["manga-sakura"] = 2.4,
                ["manga-kuro"] = 1.5, ["manga-yami"] = 1.5, ["manga-yoru"] = 1.4 }
  for id, t in pairs(tokens.themes) do
    it(id .. ": mode inks on wibar_bg", function()
      local floor = skin.of(id) == "nahui" and 3 or GAP[id]
      assert.is_number(floor, id .. " has no recorded floor")
      for _, role in ipairs(MODES) do
        local r = contrast.ratio(t[role], t.wibar_bg)
        assert.is_true(r >= floor, ("%s %s on wibar_bg is %.2f"):format(id, role, r))
      end
    end)
  end
end)
