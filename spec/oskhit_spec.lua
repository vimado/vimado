local oskhit = require("vimado.oskhit")

describe("oskhit.over", function()
  local bar = { x = 0, y = 600, width = 640, height = 200, kind = "oskbar" }
  local ext = { x = 700, y = 650, width = 200, height = 150, kind = "ext" }

  it("is nil with no keyboard shown", function()
    assert.is_nil(oskhit.over(nil, 10, 610))
    assert.is_nil(oskhit.over({}, 10, 610))
  end)

  it("is nil for nil coordinates", function()
    assert.is_nil(oskhit.over({ bar }, nil, 610))
    assert.is_nil(oskhit.over({ bar }, 10, nil))
  end)

  it("holds a point inside, on the top-left edge", function()
    assert.equals(bar, oskhit.over({ bar }, 0, 600))
    assert.equals(bar, oskhit.over({ bar }, 320, 700))
  end)

  it("excludes the right and bottom edges and what is beyond", function()
    assert.is_nil(oskhit.over({ bar }, 640, 700))
    assert.is_nil(oskhit.over({ bar }, 320, 800))
    assert.is_nil(oskhit.over({ bar }, -1, 700))
    assert.is_nil(oskhit.over({ bar }, 320, 599))
  end)

  it("returns the box it is over when both are shown", function()
    assert.equals(ext, oskhit.over({ bar, ext }, 750, 660))
    assert.equals(bar, oskhit.over({ bar, ext }, 10, 610))
    assert.is_nil(oskhit.over({ bar, ext }, 10, 500))
  end)
end)
