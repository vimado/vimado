local owner = require("vimado.notify_owner")

local function tmpfile(text)
  local p = os.tmpname()
  local f = assert(io.open(p, "w")); f:write(text); f:close()
  return p
end

describe("notify_owner", function()
  it("asks the bus for the pid behind the well-known name", function()
    assert.are.equal("org.freedesktop.Notifications", owner.CMD[#owner.CMD])
    assert.are.equal("GetConnectionUnixProcessID", owner.CMD[#owner.CMD - 2])
  end)

  it("parses busctl's reply", function()
    assert.are.equal(1050, owner.parse_pid("u 1050\n"))
    assert.is_nil(owner.parse_pid(""))
    assert.is_nil(owner.parse_pid(nil))
  end)

  it("reads a pid from a stat line and a comm file", function()
    local stat = tmpfile("4242 (awesome) S 1 4242 4242 0 -1\n")
    local comm = tmpfile("dunst\n")
    assert.are.equal(4242, owner.self_pid(stat))
    assert.are.equal("dunst", owner.read_comm(comm))
    assert.is_nil(owner.read_comm("/nonexistent/comm"))
    os.remove(stat); os.remove(comm)
  end)

  it("knows its own pid from /proc/self", function()
    assert.is_number(owner.self_pid())
  end)

  it("says vimado when the owner is this awesome", function()
    local s = owner.classify{ stdout = "u 7\n", code = 0, self_pid = 7, comm = "awesome" }
    assert.are.same({ status = "vimado", pid = 7, comm = "awesome" }, s)
    assert.is_nil(owner.describe(s))
  end)

  it("names another owner, even another awesome", function()
    local s = owner.classify{ stdout = "u 9\n", code = 0, self_pid = 7, comm = "dunst" }
    assert.are.same({ status = "other", pid = 9, comm = "dunst" }, s)
    local msg = owner.describe(s)
    assert.is_truthy(msg:find("dunst (pid 9)", 1, true))
    assert.are.equal("other", owner.classify{ stdout = "u 9", code = 0, self_pid = 7, comm = "awesome" }.status)
  end)

  it("stays quiet when the warning is turned off", function()
    local s = owner.classify{ stdout = "u 9\n", code = 0, self_pid = 7, comm = "dunst" }
    assert.is_nil(owner.describe(s, false))
    assert.is_truthy(owner.describe(s, true))
  end)

  it("falls back to the pid when comm is unreadable", function()
    local msg = owner.describe(owner.classify{ stdout = "u 9", code = 0, self_pid = 7 })
    assert.is_truthy(msg:find("pid 9", 1, true))
  end)

  it("says unknown, with the error, when the query fails", function()
    local s = owner.classify{ stdout = "", stderr = "Call failed: The connection does not exist\n",
      code = 1, self_pid = 7 }
    assert.are.same({ status = "unknown", error = "Call failed: The connection does not exist" }, s)
    assert.is_nil(owner.describe(s))
  end)

  it("retries an unknown owner on a schedule, then gives up (#588)", function()
    local u = { status = "unknown", error = "name has no owner" }
    assert.are.equal(1, owner.retry_delay(u, 0))
    assert.are.equal(2, owner.retry_delay(u, 1))
    assert.are.equal(5, owner.retry_delay(u, 2))
    assert.is_nil(owner.retry_delay(u, 3))
    assert.are.equal(1, owner.retry_delay(u))
  end)

  it("does not retry a settled owner or a missing busctl", function()
    assert.is_nil(owner.retry_delay({ status = "vimado", pid = 7 }, 0))
    assert.is_nil(owner.retry_delay({ status = "other", pid = 9 }, 0))
    assert.is_nil(owner.retry_delay({ status = "unknown", no_busctl = true }, 0))
  end)
end)
