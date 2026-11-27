local cc = dofile("bin/check-components.lua")

local README = [[
# vimado

## Components

| Group | Components |
|---|---|
| Shell | Bar [vimado wibar] · Launcher rofi prompt [n rofi, m `>` prompt] · Desktop [m Shell] |
| Book | BookPage + spread · Toc [m, n] |

## Next
]]

local function manifest()
  return {
    exclude = { "Cover" },
    components = {
      Bar = { owner = "vimado", upstream = {} },
      Launcher = { owner = "vimado", upstream = { "Launcher" }, note = "rofi, not the start menu" },
      Desktop = { owner = "vimado", upstream = { "Shell" } },
      BookPage = { owner = "manga", upstream = { "BookPage" } },
      Toc = { owner = "manga", upstream = { "Toc" } },
    },
    notPorted = { Taskbar = "replaced by Bar" },
  }
end

local VIMADO = { "Bar", "BookPage", "Cover", "Desktop", "Launcher", "Toc" }
local MANGA = { "BookPage", "Cover", "Launcher", "Shell", "Taskbar", "Toc" }

describe("check-components", function()
  it("passes an in-sync manifest", function()
    assert.are.same({}, cc.check(manifest(), VIMADO, MANGA, README))
  end)

  it("reads the tag after a card's first mention outside brackets", function()
    local rows = { "Desktop [m Shell] · Shell thing [vimado]", "Toc · ReaderSettings [m, n]" }
    assert.are.equal("m Shell", cc.tag(rows, "Desktop"))
    assert.are.equal("vimado", cc.tag(rows, "Shell"))
    assert.are.equal("m, n", cc.tag(rows, "Toc"))
    assert.is_nil(cc.tag(rows, "Reader"))  -- ReaderSettings is not Reader
  end)

  it("treats only a bare m as manga (t)ui", function()
    assert.is_true(cc.names_manga("m, n"))
    assert.is_true(cc.names_manga("n rofi, m `>` prompt"))
    assert.is_true(cc.names_manga("m palette + vimado WM half"))
    assert.is_false(cc.names_manga("vimado wibar, fllowm shell"))
    assert.is_false(cc.names_manga("vimado"))
  end)

  it("fails when the same component is authored in both places without a note", function()
    local m = manifest()
    m.components.Toc = { owner = "vimado", upstream = {} }
    local errs = table.concat(cc.check(m, VIMADO, MANGA, README:gsub("Toc %[m, n%]", "Toc [vimado]")), "\n")
    assert.matches("Toc: owner vimado, but manga %(t%)ui has a card of the same name", errs)
  end)

  it("fails on a README tag that disagrees with the manifest", function()
    local errs = cc.check(manifest(), VIMADO, MANGA, README:gsub("Toc %[m, n%]", "Toc [vimado]"))
    -- the untagged BookPage inherits the row's next tag, like Toc
    assert.are.equal(2, #errs)
    assert.matches("^BookPage: README tag %[vimado%] lacks m", errs[1])
    assert.matches("^Toc: README tag %[vimado%] lacks m", errs[2])
  end)

  it("fails on unmapped cards on either side", function()
    local errs = table.concat(cc.check(manifest(), { "Bar", "BookPage", "Desktop", "Launcher", "Toc", "OSD" },
      { "BookPage", "Launcher", "Shell", "Taskbar", "Toc", "NavRail" }, README), "\n")
    assert.matches("OSD: vimado card missing from the manifest", errs)
    assert.matches("NavRail: manga %(t%)ui card neither followed", errs)
  end)

  it("fails on an upstream card that doesn't exist and a manga owner without one", function()
    local m = manifest()
    m.components.BookPage = { owner = "manga", upstream = {} }
    m.components.Toc = { owner = "manga", upstream = { "Contents" } }
    local errs = table.concat(cc.check(m, VIMADO, MANGA, README), "\n")
    assert.matches("BookPage: owner manga needs the upstream cards it follows", errs)
    assert.matches("Toc: upstream card Contents does not exist", errs)
  end)
end)
