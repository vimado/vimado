local transport = require("vimado.mcp.transport")

local function env(t) return function(k) return t[k] end end

describe("mcp.transport.socket_path", function()
  it("lives in $XDG_RUNTIME_DIR/vimado, one socket per display", function()
    local e = env{ XDG_RUNTIME_DIR = "/run/user/1000", DISPLAY = ":1" }
    assert.are.equal("/run/user/1000/vimado", transport.socket_dir(e))
    assert.are.equal("/run/user/1000/vimado/mcp-1.sock", transport.socket_path(e))
  end)

  it("keeps the screen number and drops the host", function()
    local e = env{ XDG_RUNTIME_DIR = "/r", DISPLAY = "localhost:10.0" }
    assert.are.equal("/r/vimado/mcp-10.0.sock", transport.socket_path(e))
  end)

  it("never falls back to a shared dir", function()
    local p, err = transport.socket_path(env{ DISPLAY = ":1" })
    assert.is_nil(p)
    assert.are.equal("XDG_RUNTIME_DIR is not set", err)
    p, err = transport.socket_path(env{ XDG_RUNTIME_DIR = "/r" })
    assert.is_nil(p)
    assert.are.equal("DISPLAY is not set", err)
  end)
end)

describe("mcp.transport.overlay_path", function()
  it("sits beside the socket, one per display", function()
    local e = env{ XDG_RUNTIME_DIR = "/r", DISPLAY = "localhost:10.0" }
    assert.are.equal("/r/vimado/overlay-10.0.json", transport.overlay_path(e))
    assert.are.equal("/r/vimado/diff-10.0", transport.diff_dir(e))
    assert.are.equal("XDG_RUNTIME_DIR is not set", select(2, transport.overlay_path(env{ DISPLAY = ":1" })))
  end)
end)

describe("mcp.transport.framer", function()
  it("splits lines across chunks and strips CR", function()
    local f = transport.framer(100)
    assert.are.same({}, f:feed('{"a":'))
    assert.are.same({ '{"a":1}', "x" }, f:feed('1}\r\nx\n'))
    assert.are.same({ "y" }, f:feed("\ny\n"))  -- empty lines dropped
  end)

  it("refuses a line over the cap", function()
    local f = transport.framer(8)
    local lines, err = f:feed("123456789")
    assert.is_nil(lines)
    assert.are.equal("line over 8 bytes", err)
  end)

  it("defaults to a 1 MiB cap", function()
    assert.are.equal(1024 * 1024, transport.MAX_LINE)
  end)
end)

describe("mcp.transport.clip", function()
  it("keeps short strings and nil", function()
    assert.are.equal("kitty", transport.clip("kitty", 10))
    assert.is_nil(transport.clip(nil, 10))
  end)

  it("cuts on a UTF-8 boundary and marks the cut", function()
    assert.are.equal("ザワ…", transport.clip("ザワザワ", 2))
  end)

  it("replaces invalid UTF-8 rather than emit broken JSON", function()
    assert.are.equal("a?b", transport.clip("a\255b", 10))
  end)
end)
