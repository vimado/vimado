local utf8 = require("vimado.luacompat").utf8
local dmenu = require("vimado.dmenu")

local function req(head, body) return "vimado-dmenu 1\n" .. head .. "\n" .. body end

describe("vimado.dmenu", function()
  it("names the socket per display, beside the MCP one", function()
    local env = { XDG_RUNTIME_DIR = "/run/user/1000", DISPLAY = ":47" }
    assert.equal("/run/user/1000/vimado/dmenu-47.sock", dmenu.socket_path(function(k) return env[k] end))
  end)

  it("parses the header and the rows, keeping each line as it came", function()
    local r = assert(dmenu.parse(req("prompt=pick\nlines=5\n", "a\r\nb c\n\nd")))
    assert.equal("pick", r.prompt)
    assert.equal(5, r.lines)
    assert.same({ { label = "a", line = "a" }, { label = "b c", line = "b c" }, { label = "d", line = "d" } }, r.rows)
  end)

  it("takes a request with no options and no rows", function()
    local r = assert(dmenu.parse("vimado-dmenu 1\n\n"))
    assert.is_nil(r.prompt)
    assert.is_nil(r.lines)
    assert.same({}, r.rows)
  end)

  it("treats lines=0 and an empty prompt as unset", function()
    local r = assert(dmenu.parse(req("prompt=\nlines=0\n", "")))
    assert.is_nil(r.prompt)
    assert.is_nil(r.lines)
  end)

  it("treats an empty lines as unset", function()
    assert.is_nil(assert(dmenu.parse(req("lines=\n", ""))).lines)
  end)

  it("ignores header keys it doesn't know", function()
    assert.truthy(dmenu.parse(req("colour=red\n", "a\n")))
  end)

  it("refuses a request that isn't one", function()
    assert.same({ nil, "no header" }, { dmenu.parse("a\nb\n") })
    assert.same({ nil, "not a vimado-dmenu 1 request" }, { dmenu.parse("vimado-dmenu 2\n\na\n") })
    assert.same({ nil, "bad header line" }, { dmenu.parse(req("what\n", "")) })
    assert.same({ nil, "lines must be a count" }, { dmenu.parse(req("lines=x\n", "")) })
    assert.same({ nil, "lines must be a count" }, { dmenu.parse(req("lines=-1\n", "")) })
  end)

  it("refuses input past the cap", function()
    local saved = dmenu.MAX_INPUT
    dmenu.MAX_INPUT = 20
    local ok, err = dmenu.parse(req("", "0123456789\n0123456789\n"))
    dmenu.MAX_INPUT = saved
    assert.is_nil(ok)
    assert.matches("input over 20 bytes", err)
  end)

  it("clips long and invalid labels but prints the raw line", function()
    local long = ("x"):rep(dmenu.MAX_LABEL + 10)
    local r = assert(dmenu.parse(req("", long .. "\n\255ab\n")))
    assert.equal(dmenu.MAX_LABEL + 1, utf8.len(r.rows[1].label)) -- + the ellipsis
    assert.equal(long, r.rows[1].line)
    assert.equal("?ab", r.rows[2].label)
    assert.equal("\255ab", r.rows[2].line)
  end)

  it("reads tens of thousands of rows", function()
    local t = {}
    for i = 1, 30000 do t[i] = "row " .. i end
    local r = assert(dmenu.parse(req("", table.concat(t, "\n") .. "\n")))
    assert.equal(30000, #r.rows)
    assert.equal("row 30000", r.rows[30000].line)
  end)

  describe("pick_text", function()
    local row = { label = "a", line = "a" }
    it("prints the selected row", function() assert.equal("a", dmenu.pick_text(row, "x", false)) end)
    it("prints the query with Shift", function() assert.equal("x", dmenu.pick_text(row, "x", true)) end)
    it("prints the query when nothing matched", function() assert.equal("x", dmenu.pick_text(nil, "x", false)) end)
    it("prints an empty line for nothing at all", function() assert.equal("", dmenu.pick_text(nil, nil, false)) end)
  end)

  it("frames the replies as one line each", function()
    assert.equal("ok\ta b\n", dmenu.reply_ok("a b"))
    assert.equal("cancel\n", dmenu.REPLY_CANCEL)
    assert.equal("error\tbad x\n", dmenu.reply_error("bad\nx"))
  end)
end)
