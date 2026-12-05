local dn = require("vimado.daynight")

-- local-time epochs, so the spec holds in any TZ
local function at(h, m, day)
  return os.time({ year = 2026, month = 3, day = day or 10, hour = h, min = m, sec = 0 })
end
local AT = { day = "07:00", night = "19:30" }
local THEMES = { ["manga-kami"] = {}, ["manga-yoru"] = {} }
local function no_err() return nil end

describe("vimado.daynight", function()
  describe("clock", function()
    it("parses HH:MM and H:MM", function()
      assert.equal(7 * 3600, dn.clock("07:00"))
      assert.equal(7 * 3600 + 5 * 60, dn.clock("7:05"))
      assert.equal(23 * 3600 + 59 * 60, dn.clock("23:59"))
    end)
    it("rejects out-of-range and garbled times", function()
      for _, s in ipairs({ "24:00", "12:60", "7", "07:00:00", "noon", "" }) do
        assert.is_nil(dn.clock(s), s)
      end
      assert.is_nil(dn.clock(700))
    end)
  end)

  describe("check", function()
    local function check(pair, id_err) return dn.check(pair, THEMES, id_err or no_err) end
    it("accepts a pair with or without a schedule", function()
      assert.is_nil(check({ day = "manga-kami", night = "manga-yoru" }))
      assert.is_nil(check({ day = "manga-kami", night = "manga-yoru", at = AT, defer = "idle" }))
      assert.is_nil(check({ day = "manga-kami", night = "manga-yoru", at = AT, defer = false }))
    end)
    it("rejects missing or unknown ids", function()
      assert.matches("'theme.night' must be a theme id", check({ day = "manga-kami" }))
      assert.matches("'theme.day' \"nope\" is not a theme", check({ day = "nope", night = "manga-yoru" }))
    end)
    it("passes the caller's id error through", function()
      local err = check({ day = "paper", night = "manga-yoru" },
        function(key, id) return id == "paper" and key .. " renamed" or nil end)
      assert.equal("theme.day renamed", err)
    end)
    it("rejects unknown keys", function()
      assert.matches("'theme.dusk': unknown key", check({ day = "manga-kami", night = "manga-yoru", dusk = 1 }))
      assert.matches("'theme.at.noon': unknown key",
        check({ day = "manga-kami", night = "manga-yoru", at = { day = "07:00", night = "19:00", noon = "12:00" } }))
    end)
    it("validates the times", function()
      local base = { day = "manga-kami", night = "manga-yoru" }
      base.at = "07:00"
      assert.matches("'theme.at' must be a table", check(base))
      base.at = { day = "07:00" }
      assert.matches("'theme.at.night' must be", check(base))
      base.at = { day = "25:00", night = "19:00" }
      assert.matches("'theme.at.day' must be", check(base))
      base.at = { day = "07:00", night = "7:00" }
      assert.matches("day and night must differ", check(base))
    end)
    it("validates defer", function()
      assert.matches("'theme.defer' must be \"idle\"",
        check({ day = "manga-kami", night = "manga-yoru", at = AT, defer = "lazy" }))
      assert.matches("needs 'theme.at'", check({ day = "manga-kami", night = "manga-yoru", defer = "idle" }))
    end)
  end)

  describe("mode_at", function()
    it("is day between day and night", function()
      assert.equal("night", dn.mode_at(AT, at(6, 59)))
      assert.equal("day", dn.mode_at(AT, at(7, 0)))
      assert.equal("day", dn.mode_at(AT, at(19, 29)))
      assert.equal("night", dn.mode_at(AT, at(19, 30)))
      assert.equal("night", dn.mode_at(AT, at(0, 0)))
    end)
    it("wraps when night comes before day on the clock", function()
      local late = { day = "22:00", night = "04:00" }  -- a night-shift worker
      assert.equal("day", dn.mode_at(late, at(23, 0)))
      assert.equal("day", dn.mode_at(late, at(3, 59)))
      assert.equal("night", dn.mode_at(late, at(4, 0)))
      assert.equal("night", dn.mode_at(late, at(21, 59)))
    end)
  end)

  describe("next_switch", function()
    it("is the next boundary today", function()
      assert.equal(at(7, 0), dn.next_switch(AT, at(3, 0)))
      assert.equal(at(19, 30), dn.next_switch(AT, at(7, 0)))
    end)
    it("rolls over to tomorrow", function()
      assert.equal(at(7, 0, 11), dn.next_switch(AT, at(19, 30)))
      assert.equal(at(7, 0, 11), dn.next_switch(AT, at(23, 59)))
    end)
    it("crosses a month end", function()
      local now = os.time({ year = 2026, month = 3, day = 31, hour = 21, min = 0 })
      assert.equal(os.time({ year = 2026, month = 4, day = 1, hour = 7, min = 0 }), dn.next_switch(AT, now))
    end)
  end)

  describe("override file", function()
    it("round-trips", function()
      assert.same({ mode = "night", expires = 1234 }, dn.parse(dn.encode("night", 1234)))
      assert.same({ mode = "day", expires = 0 }, dn.parse(dn.encode("day")))
    end)
    it("refuses garbage", function()
      assert.is_nil(dn.parse(nil))
      assert.is_nil(dn.parse("dusk 12"))
      assert.is_nil(dn.parse("night"))
    end)
    it("holds a manual switch until the next scheduled one", function()
      local pair = { day = "a", night = "b", at = AT }
      assert.same({ mode = "night", expires = at(19, 30) }, dn.override(pair, "night", at(12, 0)))
      assert.same({ mode = "night", expires = 0 }, dn.override({ day = "a", night = "b" }, "night", at(12, 0)))
    end)
  end)

  describe("current", function()
    local pair = { day = "a", night = "b", at = AT }
    it("follows the schedule", function()
      assert.equal("day", dn.current(pair, at(12, 0)))
      assert.equal("night", dn.current(pair, at(22, 0)))
    end)
    it("keeps a live override, drops an expired one", function()
      local o = { mode = "night", expires = at(19, 30) }
      assert.equal("night", dn.current(pair, at(12, 0), o))
      assert.equal("night", dn.current(pair, at(19, 30), { mode = "night", expires = at(19, 30) }))
      assert.equal("day", dn.current(pair, at(7, 0, 11), o))
    end)
    it("is day without a schedule, else the override for good", function()
      local bare = { day = "a", night = "b" }
      assert.equal("day", dn.current(bare, at(22, 0)))
      assert.equal("night", dn.current(bare, at(22, 0), { mode = "night", expires = 0 }))
    end)
  end)

  describe("may_switch", function()
    it("switches on time unless deferred", function()
      assert.is_true(dn.may_switch({ at = AT }, { idle = false }))
    end)
    it("waits for logind's idle hint with defer = idle", function()
      local pair = { at = AT, defer = "idle" }
      assert.is_false(dn.may_switch(pair, { idle = false }))
      assert.is_true(dn.may_switch(pair, { idle = true }))
    end)
    it("fails open without an idle source", function()
      assert.is_true(dn.may_switch({ at = AT, defer = "idle" }, nil))
    end)
  end)

  it("maps words to modes", function()
    assert.equal("day", dn.mode_of("light"))
    assert.equal("night", dn.mode_of("dark"))
    assert.equal("night", dn.mode_of("night"))
    assert.is_nil(dn.mode_of("toggle"))
    assert.equal("day", dn.other("night"))
    assert.equal("night", dn.other("day"))
  end)

  it("names the portal's color-scheme", function()
    assert.same({ "gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-dark" },
      dn.gsettings_argv(true))
    assert.equal("prefer-light", dn.color_scheme(false))
  end)

  it("keeps one file per display", function()
    assert.equal("/run/user/1/vimado/daynight-0", dn.path("/run/user/1", ":0"))
    assert.equal("/run/user/1/vimado/daynight-request-5.0", dn.path("/run/user/1", "host:5.0", "daynight-request"))
    assert.is_nil(dn.path(nil, ":0"))
  end)
end)
