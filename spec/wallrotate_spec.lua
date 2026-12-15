local wr = require("vimado.wallrotate")

describe("wallrotate (#289)", function()
  describe("validate", function()
    it("takes a path or a full table", function()
      assert.is_nil(wr.validate("full", "~/walls"))
      assert.is_nil(wr.validate("full", { dir = "~/w", portrait = "~/p", interval = 5, order = "name" }))
      assert.is_nil(wr.validate("full", { dir = "w", recursive = true }))
      assert.is_nil(wr.validate("panel", { dir = "w" }))
    end)

    it("names the bad key", function()
      assert.matches("'wallpaper_images.full' must be a path or a table", wr.validate("full", 3), 1, true)
      assert.are.equal("unknown key 'wallpaper_images.full.every' (one of: dir, interval, order, portrait, recursive)",
        wr.validate("full", { dir = "w", every = 5 }))
      assert.are.equal("'wallpaper_images.full.dir' is required", wr.validate("full", { interval = 60 }))
      assert.are.equal("'wallpaper_images.panel.portrait' must be a string",
        wr.validate("panel", { dir = "w", portrait = true }))
      assert.are.equal("'wallpaper_images.full.order' must be one of: name, random",
        wr.validate("full", { dir = "w", order = "shuffle" }))
      assert.are.equal("'wallpaper_images.full.recursive' must be a boolean",
        wr.validate("full", { dir = "w", recursive = "yes" }))
    end)

    it("wants a whole interval of at least MIN_INTERVAL seconds", function()
      local want = "'wallpaper_images.full.interval' must be a whole number of seconds >= 5"
      assert.are.equal(want, wr.validate("full", { dir = "w", interval = 1 }))
      assert.are.equal(want, wr.validate("full", { dir = "w", interval = 7.5 }))
      assert.are.equal("'wallpaper_images.full.interval' must be a number",
        wr.validate("full", { dir = "w", interval = "60" }))
    end)
  end)

  describe("spec", function()
    it("resolves paths and fills the defaults", function()
      assert.are.same({ dir = "/home/k/w", interval = 60, order = "random" },
        wr.spec({ dir = "~/w" }, "/home/k", "/opt/vimado/"))
      assert.are.same({ dir = "/opt/vimado/wallpapers", portrait = "/p", interval = 5, order = "name" },
        wr.spec({ dir = "wallpapers", portrait = "/p", interval = 5, order = "name" }, "/home/k", "/opt/vimado/"))
    end)

    it("carries recursive", function()
      assert.is_true(wr.spec({ dir = "/w", recursive = true }, "/home/k", "/r/").recursive)
      assert.is_nil(wr.spec({ dir = "/w", recursive = false }, "/home/k", "/r/").recursive)
    end)

    it("gives a plain directory the defaults", function()
      assert.are.same({ dir = "/w", interval = 60, order = "random" }, wr.dir_spec("/w"))
    end)
  end)

  describe("dir_for", function()
    local spec = { dir = "/land", portrait = "/port" }
    it("picks portrait only when taller than wide", function()
      assert.are.equal("/land", wr.dir_for(spec, 1920, 1080))
      assert.are.equal("/port", wr.dir_for(spec, 1080, 1920))
      assert.are.equal("/land", wr.dir_for(spec, 1000, 1000))
    end)
    it("falls back to dir without a portrait one", function()
      assert.are.equal("/land", wr.dir_for({ dir = "/land" }, 1080, 1920))
    end)
  end)

  describe("images", function()
    it("keeps image files by extension, sorted, skipping hidden ones", function()
      local out = wr.images("/w/b.PNG\n/w/notes.txt\n/w/a.jpg\n/w/.thumb.png\n/w/c.svg\n/w/README\n")
      assert.are.same({ "/w/a.jpg", "/w/b.PNG", "/w/c.svg" }, out)
    end)
    it("is empty for no output", function()
      assert.are.same({}, wr.images(""))
      assert.are.same({}, wr.images(nil))
    end)
  end)

  describe("find_argv", function()
    it("lists the top level only by default", function()
      assert.are.same({ "find", "-L", "/w", "-maxdepth", "1", "-type", "f" }, wr.find_argv("/w"))
    end)
    it("walks the whole tree when recursive, pruning hidden entries below the start", function()
      assert.are.same({ "find", "-L", "/w", "-mindepth", "1", "-name", ".*", "-prune", "-o",
        "-type", "f", "-print" }, wr.find_argv("/w", true))
    end)
  end)

  describe("listing", function()
    local loop = "find: File system loop detected\n"
    it("gives the images of a clean run", function()
      assert.are.same({ "/w/a.png" }, wr.listing("/w/a.png\n", "", 0))
    end)
    it("says why there is nothing", function()
      local list, msg = wr.listing("", "", 0)
      assert.is_nil(list)
      assert.are.equal("no images (recursive = true also searches subfolders)", msg)
      assert.are.equal("no images", select(2, wr.listing("", "", 0, true)))
      assert.are.equal("find: nope", select(2, wr.listing("", "find: nope\n", 1)))
      assert.are.equal("find: File system loop detected", select(2, wr.listing("", loop, 1, true)))
    end)
    it("keeps a recursive listing that found images despite an error", function()
      assert.are.same({ "/w/s/a.png" }, wr.listing("/w/s/a.png\n", loop, 1, true))
    end)
    it("fails a top-level listing on any error", function()
      local list, msg = wr.listing("/w/a.png\n", "find: bad\n", 1)
      assert.is_nil(list)
      assert.are.equal("find: bad", msg)
    end)
  end)

  describe("pick", function()
    local list = { "/w/a", "/w/b", "/w/c" }
    local function never() error("rand called") end

    it("is nil for an empty list", function()
      assert.is_nil(wr.pick({}, "random", nil, never))
      assert.is_nil(wr.pick({}, "name", "/w/a", never))
    end)

    it("walks names in order and wraps", function()
      assert.are.equal("/w/a", wr.pick(list, "name", nil, never))
      assert.are.equal("/w/b", wr.pick(list, "name", "/w/a", never))
      assert.are.equal("/w/a", wr.pick(list, "name", "/w/c", never))
    end)

    it("continues after a removed image by name", function()
      assert.are.equal("/w/c", wr.pick(list, "name", "/w/bb", never))
      assert.are.equal("/w/a", wr.pick(list, "name", "/w/z", never))
    end)

    it("never repeats the previous image at random", function()
      for r = 1, 2 do
        local got = wr.pick(list, "random", "/w/b", function(n) assert.are.equal(2, n); return r end)
        assert.are_not.equal("/w/b", got)
      end
      assert.are.equal("/w/a", wr.pick(list, "random", "/w/b", function() return 1 end))
      assert.are.equal("/w/c", wr.pick(list, "random", "/w/b", function() return 2 end))
    end)

    it("draws from the whole list without a previous one", function()
      assert.are.equal("/w/c", wr.pick(list, "random", nil, function(n) assert.are.equal(3, n); return 3 end))
      assert.are.equal("/w/b", wr.pick(list, "random", "/gone", function() return 2 end))
    end)

    it("repeats a lone image", function()
      assert.are.equal("/w/a", wr.pick({ "/w/a" }, "random", "/w/a", never))
    end)
  end)
end)
