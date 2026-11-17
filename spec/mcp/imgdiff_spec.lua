local imgdiff = require("vimado.mcp.imgdiff")

describe("mcp.imgdiff", function()
  it("takes capture-ui.sh files and snapshots by name", function()
    assert.are.same({ kind = "screens", rel = "empty-tag.png" }, imgdiff.parse_baseline("screens/empty-tag.png"))
    assert.are.same({ kind = "screens", rel = "dpi/a_1.png" }, imgdiff.parse_baseline("screens/dpi/a_1.png"))
    assert.are.same({ kind = "snap", rel = "before-1" }, imgdiff.parse_baseline("snap/before-1"))
  end)

  it("never takes a path", function()
    for _, bad in ipairs({ "screens/../x.png", "screens/a/b.png", "screens/x.jpg", "screens/.x.png",
        "/etc/passwd", "snap/../x", "snap/", "snap/a.b", "docs/screens/x.png" }) do
      assert.is_nil(imgdiff.parse_baseline(bad), bad)
    end
  end)

  it("counts the snapshots in the diff dir", function()
    assert.are.equal(2, imgdiff.count_snaps({ "snap-a.png", "snap-b_1.png", "current-3.png", "diff-3.png", "x" }))
  end)

  it("reads the fraction from magick's answer", function()
    assert.are.equal(0.00666667, imgdiff.parse_compare("0.666667 (0.00666667)", 1, 10, 10))
    assert.are.equal(0, imgdiff.parse_compare("0 (0)", 0, 10, 10))
    assert.are.equal(0.25, imgdiff.parse_compare("25", 1, 10, 10))
    assert.matches("magick compare failed: image widths differ",
      select(2, imgdiff.parse_compare("image widths differ\n", 2, 10, 10)))
  end)
end)
