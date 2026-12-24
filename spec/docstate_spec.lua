local docstate = require("vimado.docstate")

local screens = {
  [1] = { selected = 2, lines = {
    { windows = { 101, 102 } },
    { name = "web", layout = "max", pinned = true, windows = { 103, 101 } },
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
    assert.is_true(back[1].lines[2].pinned)
    assert.is_nil(back[1].lines[1].pinned)
    assert.are.same({}, back[2].lines[1].windows)
  end)

  it("keeps a line's ink (#229); nil stays nil, a non-string is refused", function()
    local back = assert(docstate.decode(docstate.encode({ [1] = { selected = 1, lines = {
      { ink = "blue", windows = {} }, { windows = {} } } } })))
    assert.are.equal("blue", back[1].lines[1].ink)
    assert.is_nil(back[1].lines[2].ink)
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"ink":3,"windows":[]}]}}}'))
  end)

  it("keeps the zen flags (#331): a screen's global one, a line's own", function()
    local zs = { [1] = { selected = 1, zen = true, lines = {
      { zen = false, windows = {} }, { windows = {} }, { zen = true, windows = {} } } } }
    local back = assert(docstate.decode(docstate.encode(zs)))
    assert.is_true(back[1].zen)
    assert.is_false(back[1].lines[1].zen)
    assert.is_nil(back[1].lines[2].zen)
    assert.is_true(back[1].lines[3].zen)
    assert.is_nil(assert(docstate.decode(docstate.encode(screens)))[1].zen)
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"zen":1,"windows":[]}]}}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"zen":"on","lines":[{"windows":[]}]}}}'))
  end)

  it("keeps the folds (#231): a line's id and closed flag", function()
    local fs = { [1] = { selected = 1, lines = {
      { fold = 3, closed = true, windows = {} }, { fold = 3, closed = true, windows = {} }, { windows = {} } } } }
    local back = assert(docstate.decode(docstate.encode(fs)))
    assert.are.equal(3, back[1].lines[1].fold)
    assert.is_true(back[1].lines[2].closed)
    assert.is_nil(back[1].lines[3].fold)
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"fold":1.5,"windows":[]}]}}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"fold":1,"closed":1,"windows":[]}]}}}'))
  end)

  it("refuses anything off-shape, whole", function()
    assert.is_nil(docstate.decode("nope"))
    assert.is_nil(docstate.decode('{"version":3,"screens":{}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[]}}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"pinned":1,"windows":[]}]}}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"windows":["x"]}]}}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"name":3,"windows":[]}]}}}'))
  end)

  it("clamps a bad selected line to the first", function()
    local back = docstate.decode('{"version":2,"screens":{"1":{"selected":9,"lines":[{"windows":[]}]}}}')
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

describe("docstate stashed floating clients (#736)", function()
  it("round-trips a line's stashed ids; none is nil; a bad list is refused", function()
    local back = assert(docstate.decode(docstate.encode({ [1] = { selected = 1, lines = {
      { windows = { 7, 8 }, stashed = { 8 } }, { windows = {}, stashed = {} } } } })))
    assert.are.same({ 8 }, back[1].lines[1].stashed)
    assert.is_nil(back[1].lines[2].stashed)
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"windows":[],"stashed":["x"]}]}}}'))
  end)
  it("index marks the stashed windows", function()
    local idx = docstate.index({ [1] = { selected = 1, lines = { { windows = { 7, 8 }, stashed = { 8 } } } } })
    assert.is_true(idx[8].stashed)
    assert.is_nil(idx[7].stashed)
  end)
end)

describe("docstate marks (#806)", function()
  it("round-trips the letter marks and the marked flags; absent fields stay nil", function()
    local back, _, extra = docstate.decode(docstate.encode(screens, 1, { a = 101, b = 103 }, { 103 }))
    assert.is_truthy(back)
    assert.are.same({ a = 101, b = 103 }, extra.marks)
    assert.are.same({ 103 }, extra.marked)
    local _, _, none = docstate.decode(docstate.encode(screens))
    assert.is_nil(none.marks)
    assert.is_nil(none.marked)
  end)

  it("refuses a bad mark letter, a non-integer id or a marked list that isn't one", function()
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"windows":[]}]}},"marks":{"A":1}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"windows":[]}]}},"marks":{"a":"x"}}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"windows":[]}]}},"marked":["x"]}'))
    assert.is_nil(docstate.decode('{"version":2,"screens":{"1":{"lines":[{"windows":[]}]}},"marked":"x"}'))
  end)

  it("keep drops a letter or a flag whose client went during the restart", function()
    local marks, marked = docstate.keep({ a = 1, b = 2 }, { 2, 3, 2 }, { [1] = true, [3] = true })
    assert.are.same({ a = 1 }, marks)
    assert.are.same({ 3 }, marked)
    local none, noflags = docstate.keep(nil, nil, {})
    assert.is_nil(none)
    assert.is_nil(noflags)
  end)
end)

describe("docstate across sessions (#235 review)", function()
  it("is read back only by the awesome that wrote it (exec keeps its pid)", function()
    local text = docstate.encode(screens, 4242)
    assert.is_truthy(docstate.decode(text, 4242))
    local none, why = docstate.decode(text, 777)
    assert.is_nil(none)
    assert.matches("another awesome", why, 1, true)
  end)
end)

describe("docstate keeps the view (#235 review)", function()
  it("keeps the viewed lines and each line's master width and count", function()
    local text = docstate.encode({ [1] = { selected = 2, viewed = { 1, 2 }, lines = {
      { windows = {}, mwfact = 0.6, nmaster = 2 }, { windows = {} } } } }, 1)
    local back = assert(docstate.decode(text, 1))
    assert.are.same({ 1, 2 }, back[1].viewed)
    assert.are.equal(0.6, back[1].lines[1].mwfact)
    assert.are.equal(2, back[1].lines[1].nmaster)
    assert.is_nil(back[1].lines[2].mwfact)
  end)

  it("drops viewed lines that aren't there", function()
    local back = assert(docstate.decode(
      '{"version":2,"pid":1,"screens":{"1":{"selected":1,"viewed":[1,7],"lines":[{"windows":[]}]}}}', 1))
    assert.are.same({ 1 }, back[1].viewed)
  end)
end)

describe("docstate.find_layout", function()
  local list = { { name = "tile" }, { name = "fairv" }, { name = "floating" } }
  it("finds a layout by awesome's name, as save stores it", function()
    assert.are.equal(list[2], docstate.find_layout(list, "fairv"))
    assert.are.equal(list[3], docstate.find_layout(list, "floating"))
    assert.is_nil(docstate.find_layout(list, "bsp"))
    assert.is_nil(docstate.find_layout(list, nil))
  end)
end)

describe("docstate.cap", function()
  it("keeps at most max lines a screen, saying how many went", function()
    local many = { [1] = { selected = 5, viewed = { 2, 5 }, lines = {} } }
    for i = 1, 5 do many[1].lines[i] = { windows = { i } } end
    assert.are.equal(2, docstate.cap(many, 3))
    assert.are.equal(3, #many[1].lines)
    assert.are.equal(1, many[1].selected)
    assert.are.same({ 2 }, many[1].viewed)
    assert.are.equal(0, docstate.cap(many, 3))
  end)
end)
