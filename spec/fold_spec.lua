-- vimado/fold.lua (#326): the monitoring widgets' fold knob, state, polling
-- interval, gutter rows and the restart file
local fold = require("vimado.fold")

local ALL = { cpu = true, mem = true, gpu = true, net = true, vol = true, bat = true }

describe("fold knob (#326)", function()
  it("accepts a boolean per widget id", function()
    assert.is_nil(fold.check({ cpu = false }, ALL))
    assert.is_nil(fold.check(nil, ALL))
  end)

  it("names an unknown widget and a non-boolean", function()
    assert.matches("unknown key 'fold.disk' %(one of: bat, cpu, gpu, mem, net, vol%)",
      fold.check({ disk = true }, ALL))
    local bad = {}
    for k, v in pairs(ALL) do bad[k] = v end
    bad.mem = "yes"
    assert.equals("'fold.mem' must be a boolean", fold.check({ mem = "yes" }, bad))
  end)
end)

describe("folded rows in a narrow gutter", function()
  local function yes() return true end
  it("nahui: one cell to a row when a pair is wider than the room", function()
    assert.is_true(fold.single("nahui", 31, 37))
    assert.is_false(fold.single("nahui", 37, 37))
    assert.are.same({ { "cpu" }, { "mem" }, { "net" } }, fold.rows({ "cpu", "mem", "net" }, yes, true))
    assert.are.same({ { "cpu", "mem" }, { "net" } }, fold.rows({ "cpu", "mem", "net" }, yes, false))
  end)
  it("manga keeps the grid", function() assert.is_false(fold.single("manga", 30, 37)) end)
end)

describe("fold state (#326)", function()
  it("folds a widget whose default folds, until the widgets open", function()
    assert.is_true(fold.folded(ALL, false, "cpu"))
    assert.is_false(fold.folded(ALL, true, "cpu"))
    assert.is_false(fold.folded({ cpu = false }, false, "cpu"))
    assert.is_false(fold.folded(ALL, false, "disk"))
  end)

  it("shows a toggle only while some widget of the group folds by default", function()
    assert.is_true(fold.foldable(ALL, { "cpu", "mem" }))
    assert.is_false(fold.foldable({ cpu = false, mem = false, bat = true }, { "cpu", "mem" }))
  end)

  it("cuts the label to one lower-case letter when folded", function()
    assert.equals("c", fold.label("cpu", true))
    assert.equals("CPU", fold.label("cpu", false))
  end)

  it("keeps a folded value to 3 characters", function()
    assert.equals("47", fold.short(47))
    assert.equals("100", fold.short("100"))
    assert.equals("+87", fold.short("+87"))
    assert.equals("100", fold.short("+100"))
    assert.equals("12K", fold.short("12K"))
    assert.equals("0K", fold.short("512B"))
    assert.equals("2M", fold.short("2048K"))
    assert.equals("1G", fold.short("1536M"))
    assert.equals("0M", fold.short("1023K"))
    assert.equals("1G", fold.short("1100M"))
    assert.equals("--", fold.short("--"))
  end)

  it("polls a folded widget less often", function()
    assert.equals(2, fold.interval(2, false))
    assert.equals(2 * fold.SLOW, fold.interval(2, true))
    assert.is_true(fold.SLOW > 1)
  end)
end)

describe("fold rows (#326)", function()
  it("pairs folded widgets two to a row, an open one takes its own", function()
    assert.are.same({ { "cpu", "mem" }, { "gpu", "net" }, { "vol", "bat" } },
      fold.rows({ "cpu", "mem", "gpu", "net", "vol", "bat" }, function() return true end))
    local f = { cpu = true, mem = false, gpu = true, net = true, vol = true }
    assert.are.same({ { "cpu" }, { "mem" }, { "gpu", "net" }, { "vol" } },
      fold.rows({ "cpu", "mem", "gpu", "net", "vol" }, function(id) return f[id] end))
    assert.are.same({ { "cpu" }, { "mem" } },
      fold.rows({ "cpu", "mem" }, function() return false end))
    assert.are.same({}, fold.rows({}, function() return true end))
  end)
end)

describe("fold restart file (#326)", function()
  it("lives in the runtime dir per display", function()
    assert.equals("/run/user/1/vimado/fold-0.json", fold.path("/run/user/1", ":0"))
    assert.equals("/run/user/1/vimado/fold-110.0.json", fold.path("/run/user/1", "host:110.0"))
    assert.is_nil(fold.path(nil, ":0"))
    assert.is_nil(fold.path("", ":0"))
  end)

  it("round-trips the open flag for the same awesome only", function()
    assert.is_true(fold.decode(fold.encode(true, 42), 42))
    assert.is_false(fold.decode(fold.encode(false, 42), 42))
    local got, err = fold.decode(fold.encode(true, 42), 43)
    assert.is_nil(got)
    assert.matches("another awesome", err)
  end)

  it("refuses junk", function()
    assert.is_nil(fold.decode("nope", 1))
    assert.is_nil(fold.decode('{"version":99,"pid":1,"open":true}', 1))
    assert.is_nil(fold.decode(('{"version":%d,"pid":1,"open":"yes"}'):format(fold.VERSION), 1))
  end)
end)
