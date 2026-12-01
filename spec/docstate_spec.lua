local docstate = require("vimado.docstate")

local screens = {
  [1] = { selected = 2, lines = {
    { windows = { 101, 102 } },
    { name = "web", layout = "max", windows = { 103, 101 } },
  } },
  [2] = { selected = 1, lines = { { windows = {} } } },
}

describe("docstate.path", function()
  it("is one file per display under the runtime dir", function()
    assert.are.equal("/run/user/1000/vimado/document-0.json", docstate.path("/run/user/1000", ":0"))
    assert.are.equal("/r/vimado/document-5.0.json", docstate.path("/r", "host:5.0"))
  end)
  it("needs a runtime dir", function()
    assert.is_nil(docstate.path(nil, ":0"))
    assert.is_nil(docstate.path("", ":0"))
  end)
end)

describe("docstate encode / decode", function()
  it("round-trips the lines, names, layouts and windows", function()
    local back = assert(docstate.decode(docstate.encode(screens)))
    assert.are.equal(2, back[1].selected)
    assert.are.same({ 101, 102 }, back[1].lines[1].windows)
    assert.are.equal("web", back[1].lines[2].name)
    assert.are.equal("max", back[1].lines[2].layout)
    assert.are.same({}, back[2].lines[1].windows)
  end)

  it("refuses anything off-shape, whole", function()
    assert.is_nil(docstate.decode("nope"))
    assert.is_nil(docstate.decode('{"version":2,"screens":{}}'))
    assert.is_nil(docstate.decode('{"version":1,"screens":{"1":{"lines":[]}}}'))
    assert.is_nil(docstate.decode('{"version":1,"screens":{"1":{"lines":[{"windows":["x"]}]}}}'))
    assert.is_nil(docstate.decode('{"version":1,"screens":{"1":{"lines":[{"name":3,"windows":[]}]}}}'))
  end)

  it("clamps a bad selected line to the first", function()
    local back = docstate.decode('{"version":1,"screens":{"1":{"selected":9,"lines":[{"windows":[]}]}}}')
    assert.are.equal(1, back[1].selected)
  end)
end)

describe("docstate.index", function()
  it("maps each window to its screen and lines", function()
    local idx = docstate.index(screens)
    assert.are.same({ screen = 1, lines = { 1, 2 } }, idx[101])
    assert.are.same({ screen = 1, lines = { 2 } }, idx[103])
    assert.is_nil(idx[999])
  end)
end)
