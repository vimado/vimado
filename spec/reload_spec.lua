local reload = require("vimado.reload")
local settings = require("vimado.settings")

describe("reload (#290)", function()
  describe("watches", function()
    it("watches the file's directory", function()
      assert.are.same({ { dir = "/h/.config/vimado", path = "/h/.config/vimado/config.lua" } },
        reload.watches("/h/.config/vimado/config.lua"))
    end)

    it("adds a symlink target's directory, resolving a relative link", function()
      local w = reload.watches("/h/.config/vimado/config.lua", "../../dots/vimado.lua")
      assert.are.same({ dir = "/h/dots", path = "/h/dots/vimado.lua" }, w[2])
      w = reload.watches("/h/.config/vimado/config.lua", "./sub/../vimado.lua")
      assert.are.same({ dir = "/h/.config/vimado", path = "/h/.config/vimado/vimado.lua" }, w[2])
      w = reload.watches("/h/.config/vimado/config.lua", "/srv/dots/vimado.lua")
      assert.are.same({ dir = "/srv/dots", path = "/srv/dots/vimado.lua" }, w[2])
    end)

    it("normalizes the file's own path", function()
      assert.are.equal("/h/vimado/config.lua", reload.watches("/h//x/../vimado/./config.lua")[1].path)
    end)

    it("handles a file at the root", function()
      assert.are.equal("/", reload.watches("/config.lua")[1].dir)
    end)
  end)

  describe("modules (#648)", function()
    it("watches several files, each path once", function()
      local w = reload.watch_all({ { path = "/c/config.lua" }, { path = "/c/mine/bar.lua" },
        { path = "/c/config.lua" }, { path = "/c/mine/baz.lua", target = "/d/baz.lua" } })
      assert.are.same({ "/c/config.lua", "/c/mine/bar.lua", "/c/mine/baz.lua", "/d/baz.lua" },
        { w[1].path, w[2].path, w[3].path, w[4].path })
      assert.are.equal(4, #w)
      assert.are.same({ "/c", "/c/mine", "/d" }, reload.dirs(w))
    end)

    it("takes a module's save, not its siblings'", function()
      local w = reload.watch_all({ { path = "/c/config.lua" }, { path = "/c/mine/bar.lua" } })
      assert.is_true(reload.relevant(w, "/c/mine/bar.lua", nil, "CHANGED"))
      assert.is_true(reload.relevant(w, "/c/mine/.bar.lua.swp~", "/c/mine/bar.lua", "RENAMED"))
      assert.is_false(reload.relevant(w, "/c/mine/other.lua", nil, "CHANGED"))
    end)

    it("snapshots every file; a missing config is nil, a missing module empty", function()
      local files = { ["/c/config.lua"] = "return {}", ["/c/m.lua"] = "x" }
      local function read(p) return files[p] end
      local a = reload.snapshot({ "/c/config.lua", "/c/m.lua" }, read)
      files["/c/m.lua"] = "y"
      local b = reload.snapshot({ "/c/config.lua", "/c/m.lua" }, read)
      assert.are_not.equal(a, b)
      assert.are.equal("restart", reload.decide(a, b, nil))
      files["/c/m.lua"] = nil
      assert.is_string(reload.snapshot({ "/c/config.lua", "/c/m.lua" }, read))
      files["/c/config.lua"] = nil
      assert.is_nil(reload.snapshot({ "/c/config.lua", "/c/m.lua" }, read))
    end)
  end)

  describe("relevant", function()
    local w = reload.watches("/c/config.lua")

    it("takes writes to the file", function()
      assert.is_true(reload.relevant(w, "/c/config.lua", nil, "CHANGED"))
      assert.is_true(reload.relevant(w, "/c/config.lua", nil, "CHANGES_DONE_HINT"))
      assert.is_true(reload.relevant(w, "/c/config.lua", nil, "CREATED"))
    end)

    it("takes a temp file renamed over it (rename-on-save)", function()
      assert.is_true(reload.relevant(w, "/c/.config.lua.swp~", "/c/config.lua", "RENAMED"))
    end)

    it("ignores siblings and attribute changes", function()
      assert.is_false(reload.relevant(w, "/c/4913", nil, "CREATED"))
      assert.is_false(reload.relevant(w, "/c/.config.lua.swp", nil, "CHANGED"))
      assert.is_false(reload.relevant(w, "/c/config.lua", nil, "ATTRIBUTE_CHANGED"))
    end)
  end)

  describe("debounce", function()
    it("waits DEBOUNCE after the last event", function()
      assert.is_nil(reload.wait(nil, 10))
      local s = reload.poke(nil, 10)
      assert.is_true(reload.wait(s, 10) > 0)
      s = reload.poke(s, 10.2)
      assert.is_true(reload.wait(s, 10.35) > 0)
      assert.is_true(reload.wait(s, 10.2 + reload.DEBOUNCE) <= 0)
    end)
  end)

  describe("decide", function()
    it("restarts on a changed, valid file", function()
      assert.are.equal("restart", reload.decide("return {}", "return { theme = 'manga-yoru' }", nil))
      assert.are.equal("restart", reload.decide(nil, "return {}", nil))
    end)

    it("refuses a changed file that doesn't validate", function()
      assert.are.equal("refuse", reload.decide("return {}", "return { theme = 1 }", "bad"))
    end)

    it("keeps the session on the same bytes or a missing file", function()
      assert.are.equal("keep", reload.decide("return {}", "return {}", nil))
      assert.are.equal("keep", reload.decide("x", "x", "bad"))
      assert.are.equal("keep", reload.decide("return {}", nil, nil))
    end)
  end)
end)

describe("settings.check_user (#290)", function()
  local function file(body)
    local p = os.tmpname()
    local f = assert(io.open(p, "w"))
    f:write(body)
    f:close()
    return p
  end

  it("passes a valid or absent file", function()
    local p = file("return { theme = 'manga-yoru', reload_on_save = true }")
    assert.is_nil(settings.check_user(p))
    os.remove(p)
    assert.is_nil(settings.check_user("/nonexistent/vimado.lua"))
  end)

  it("gives the error resolve() would skip the file for", function()
    for _, body in ipairs({ "return { theme = 'sepia' }", "return {", "return 1", "error('x')" }) do
      local p = file(body)
      local err = settings.check_user(p)
      local _, warn = settings.resolve(nil, { root = "/r/", path = p })
      assert.is_string(err)
      assert.are.equal(err .. " (user config skipped)", warn)
      os.remove(p)
    end
  end)
end)
