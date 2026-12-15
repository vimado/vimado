local lc = require("vimado.luacompat")

describe("luacompat", function()
  it("unpack / pack keep nils via n", function()
    assert.same({ 1, 2, 3 }, { lc.unpack({ 1, 2, 3 }) })
    assert.same({ 2, 3 }, { lc.unpack({ 1, 2, 3 }, 2) })
    local p = lc.pack(1, nil, nil)
    assert.equal(3, p.n)
    assert.same({ 1, nil, nil }, { lc.unpack(p, 1, p.n) })
  end)

  describe("integers", function()
    it("math_type", function()
      assert.equal("integer", lc.math_type(3))
      assert.equal("float", lc.math_type(3.5))
      assert.equal("float", lc.math_type(0 / 0))
      assert.equal("float", lc.math_type(math.huge))
      assert.is_nil(lc.math_type("3"))
      assert.is_nil(lc.math_type(nil))
    end)
    it("tointeger", function()
      assert.equal(7, lc.tointeger(7))
      assert.is_nil(lc.tointeger(7.5))
      assert.is_nil(lc.tointeger(nil))
      assert.is_nil(lc.tointeger(math.huge))
    end)
    it("is_integer", function()
      assert.is_true(lc.is_integer(1))
      assert.is_false(lc.is_integer(1.5))
      assert.is_false(lc.is_integer("1"))
    end)
  end)

  -- the pure implementation runs on every runtime; on 5.3 it is checked against the built-in
  describe("utf8 (pure)", function()
    local u = lc._build_utf8()
    local samples = { "", "abc", "é", "日本語", "a😀b", "x\0y" }

    it("len / codepoint / char round trip", function()
      assert.equal(3, u.len("日本語"))
      assert.equal(0, u.len(""))
      assert.equal(0x1F600, u.codepoint("😀"))
      assert.same({ 97, 233, 26085 }, { u.codepoint("aé日", 1, -1) })
      assert.equal("aé日😀", u.char(97, 233, 26085, 0x1F600))
    end)
    it("char rejects what it cannot encode", function()
      assert.has_error(function() u.char(0x110000) end)
      assert.has_error(function() u.char(0x7FFFFFFF) end)
      assert.has_error(function() u.char(-1) end)
      assert.equal("\xF4\x8F\xBF\xBF", u.char(0x10FFFF))
    end)
    it("len flags invalid input with the bad byte", function()
      local n, pos = u.len("a\xffb")
      assert.is_nil(n)
      assert.equal(2, pos)
      assert.is_nil(u.len("\xC0\x80")) -- overlong
      assert.is_nil(u.len("\xED\xA0\x80")) -- surrogate
      assert.is_nil(u.len("\xE6\x97")) -- truncated
    end)
    it("len with a byte range", function()
      assert.equal(2, u.len("日本語", 4))
    end)
    it("offset", function()
      assert.equal(4, u.offset("日本語", 2))
      assert.equal(10, u.offset("日本語", 4))
      assert.is_nil(u.offset("日本語", 5))
      assert.equal(7, u.offset("日本語", -1))
      assert.equal(4, u.offset("日本語", 0, 6))
    end)
    it("codes", function()
      local got = {}
      for p, cp in u.codes("aé日") do got[#got + 1] = p .. ":" .. cp end
      assert.same({ "1:97", "2:233", "4:26085" }, got)
      assert.has_error(function() for _ in u.codes("a\xff") do end end)
    end)
    it("charpattern splits characters", function()
      local got = {}
      for ch in ("aé日"):gmatch(u.charpattern) do got[#got + 1] = ch end
      assert.same({ "a", "é", "日" }, got)
    end)
    it("agrees with the built-in utf8 when there is one", function()
      if not rawget(_G, "utf8") then return end
      for _, s in ipairs(samples) do
        assert.equal(utf8.len(s), u.len(s))
        for i = 1, utf8.len(s) do assert.equal(utf8.offset(s, i), u.offset(s, i)) end
      end
      for _, bad in ipairs({ "\xff", "a\x80", "\xF8\x88\x80\x80\x80" }) do
        assert.same({ utf8.len(bad) }, { u.len(bad) })
      end
    end)
  end)

  it("exports a utf8 with the subset", function()
    for _, f in ipairs({ "len", "offset", "char", "codepoint", "codes" }) do
      assert.is_function(lc.utf8[f])
    end
    assert.is_string(lc.utf8.charpattern)
  end)
end)
