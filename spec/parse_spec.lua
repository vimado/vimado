local parse = require("vimado.widgets.parse")

describe("parse.cpu", function()
  it("computes busy percent from two /proc/stat snapshots", function()
    local a = parse.cpu_times("cpu  100 0 100 800 0 0 0 0 0 0")
    local b = parse.cpu_times("cpu  150 0 150 900 0 0 0 0 0 0")
    -- total delta = 200, idle delta = 100 -> 50% busy
    assert.are.equal(50, parse.cpu_pct(a, b))
  end)
  it("returns 0 when nothing changed", function()
    local a = parse.cpu_times("cpu 1 1 1 1 0 0 0 0")
    assert.are.equal(0, parse.cpu_pct(a, a))
  end)
end)

describe("parse.mem", function()
  it("parses `free -m` into used/total GB + pct", function()
    local out = "              total        used        free\nMem:          64000       16000       48000\nSwap:          8000           0        8000\n"
    local m = parse.mem(out)
    assert.are.equal(63, m.total)         -- 64000/1024 ~= 62.5 -> 63
    assert.are.equal(25, m.pct)           -- 16000/64000
    assert.is_true(m.used > 15 and m.used < 16)
  end)
  it("returns nil on garbage", function()
    assert.is_nil(parse.mem("nope"))
  end)
end)

describe("parse.gpu", function()
  it("parses an nvidia-smi utilization value", function()
    assert.are.equal(78, parse.gpu("78"))
    assert.are.equal(78, parse.gpu("78 %"))
  end)
  it("returns nil when there is no number", function()
    assert.is_nil(parse.gpu(""))
  end)
end)
