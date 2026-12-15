-- vimado/autostart.lua: the `autostart` knob's check and the once-per-session
-- marker (#458)
local autostart = require("vimado.autostart")

local function env(t) return function(k) return t[k] end end

-- /proc/<pid>/stat with a start time in field 22
local function stat(pid, start)
  return ("%d (awesome (x)) S 1 1 1 0 -1 4194304 1 0 0 0 1 1 0 0 20 0 4 0 %d 1 1\n"):format(pid, start)
end

describe("vimado.autostart", function()
  describe("check", function()
    it("takes shell strings and argv lists", function()
      assert.is_nil(autostart.check{})
      assert.is_nil(autostart.check{ "kwalletd6", { "nextcloud", "--background" }, "sleep 1 && foo" })
      assert.is_nil(autostart.check{ { "foo", "" } })  -- an empty argument is a valid one
    end)

    it("refuses a map or a list with holes", function()
      assert.matches("'autostart' must be a list", autostart.check{ foo = "bar" }, 1, true)
      assert.matches("'autostart' must be a list", autostart.check{ "a", [3] = "b" }, 1, true)
    end)

    it("names the bad entry", function()
      for _, bad in ipairs{ "", "  ", 3, true, {}, { "" }, { "a", 1 }, { "a", [3] = "b" }, { cmd = "a" } } do
        assert.matches("'autostart[2]' must be", autostart.check{ "ok", bad }, 1, true)
      end
    end)

    it("catches an argv written without its own braces", function()
      assert.matches("'autostart[2]' starts with '-'", autostart.check{ "nextcloud", "--background" }, 1, true)
    end)
  end)

  describe("path", function()
    it("is one file per display in the runtime dir", function()
      assert.are.equal("/run/user/1/vimado/autostart-5",
        autostart.path(env{ XDG_RUNTIME_DIR = "/run/user/1", DISPLAY = ":5" }))
      assert.are.equal("/r/vimado/autostart-10.0", autostart.path(env{ XDG_RUNTIME_DIR = "/r", DISPLAY = "localhost:10.0" }))
      assert.are.equal("/r/vimado/autostart-", autostart.path(env{ XDG_RUNTIME_DIR = "/r" }))
    end)

    it("is nil without a runtime dir", function()
      assert.is_nil(autostart.path(env{ DISPLAY = ":5" }))
      assert.is_nil(autostart.path(env{ XDG_RUNTIME_DIR = "", DISPLAY = ":5" }))
    end)
  end)

  describe("the session's first start", function()
    local id = autostart.id(stat(1038, 5000))

    it("is identified by pid and start time", function()
      assert.are.equal("1038 5000", id)
      assert.is_nil(autostart.id(nil))
      assert.is_nil(autostart.id("garbage"))
    end)

    it("is one without a marker, or with another process's", function()
      assert.is_true(autostart.fresh(nil, id))
      assert.is_true(autostart.fresh("900 5000", id))
      assert.is_true(autostart.fresh(autostart.id(stat(1038, 77)), id))  -- a reused pid
    end)

    it("is not one for the process that wrote the marker (a restart)", function()
      assert.is_false(autostart.fresh(autostart.id(stat(1038, 5000)), id))
    end)
  end)
end)
