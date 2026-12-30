-- bin/release-prep.lua: steps 3 and 7 of a release (make release-prep, make release-next).
local rp = dofile("bin/release-prep.lua")

local VERSION = [[
-- vimado/version.lua — vimado's own version (SemVer).
return "0.1.2-dev"
]]

local CHANGELOG = [[
# Changelog

## Unreleased

### Fixed

- A fix.

## 0.1.1 (2026-12-29)

### Added

- A thing.

## 0.1.0 (2026-12-29)
]]

local PKGBUILD = "# Maintainer: x\npkgname=vimado\npkgver=0.1.2\npkgrel=3\npkgdesc=\"vimado\"\n"

local function files(over)
  local f = { version = VERSION, changelog = CHANGELOG, pkgbuild = PKGBUILD }
  for k, v in pairs(over or {}) do f[k] = v end
  return f
end

describe("release-prep", function()
  it("orders versions as SemVer, not as strings", function()
    assert.are.equal(-1, rp.cmp("0.1.9", "0.1.10"))
    assert.are.equal(1, rp.cmp("1.0.0", "0.99.99"))
    assert.are.equal(0, rp.cmp("0.2.0", "0.2.0"))
    assert.is_nil(rp.parse("0.2"))
    assert.is_nil(rp.parse("v0.2.0"))
    assert.is_nil(rp.parse("0.2.0-dev"))
  end)

  it("takes real days only", function()
    assert.is_true(rp.is_date("2026-12-29"))
    assert.is_true(rp.is_date("2028-02-29"))
    assert.is_false(rp.is_date("2027-02-29"))
    assert.is_false(rp.is_date("2026-13-01"))
    assert.is_false(rp.is_date("29-12-2026"))
  end)

  describe("release (step 3)", function()
    it("drops -dev, dates Unreleased and sets pkgver with pkgrel=1", function()
      local out = assert(rp.release(files(), "0.1.2", "2027-01-05"))
      assert.are.equal("0.1.2", rp.current(out.version))
      assert.truthy(out.version:find("-- vimado/version.lua", 1, true))  -- the comment stays
      assert.truthy(out.changelog:find("\n## 0.1.2 (2027-01-05)\n\n### Fixed\n", 1, true))
      assert.is_nil(out.changelog:find("## Unreleased", 1, true))
      assert.truthy(out.changelog:find("\n## 0.1.1 (2026-12-29)\n", 1, true))
      assert.truthy(out.pkgbuild:find("\npkgver=0.1.2\npkgrel=1\n", 1, true))
    end)

    it("writes what spec/version_spec.lua and the tag check read", function()
      local out = assert(rp.release(files(), "0.1.2", "2027-01-05"))
      -- bin/vimado --version: sed -n 's/^return "\(.*\)"$/vimado \1/p'
      assert.truthy(out.version:find('\nreturn "0.1.2"\n', 1, true))
      assert.truthy(out.changelog:find("\n## 0.1.2 %(%d%d%d%d%-%d%d%-%d%d%)\n"))
    end)

    it("may release a later minor than main's -dev, never an older one", function()
      assert.truthy(rp.release(files(), "0.2.0", "2027-01-05"))
      local out, why = rp.release(files(), "0.1.1", "2027-01-05")
      assert.is_nil(out)
      assert.matches("older than main's 0.1.2%-dev", why)
    end)

    it("refuses a version or a date that isn't one", function()
      assert.matches("VERSION must be X.Y.Z", select(2, rp.release(files(), "v0.1.2", "2027-01-05")))
      assert.matches("VERSION must be X.Y.Z", select(2, rp.release(files(), nil, "2027-01-05")))
      assert.matches("DATE must be YYYY%-MM%-DD", select(2, rp.release(files(), "0.1.2", "2027-1-5")))
    end)

    it("refuses a version.lua prepared already", function()
      local _, why = rp.release(files({ version = 'return "0.1.2"\n' }), "0.1.3", "2027-01-05")
      assert.matches("not a %-dev version", why)
    end)

    it("refuses a version the changelog released already", function()
      local log = CHANGELOG:gsub("## 0.1.1 %(", "## 0.1.2 (")
      local _, why = rp.release(files({ changelog = log }), "0.1.2", "2027-01-05")
      assert.matches("has a 0.1.2 section already", why)
    end)

    it("refuses a changelog with no Unreleased, two, or an empty one", function()
      local none = CHANGELOG:gsub("## Unreleased\n", "")
      assert.matches("it has 0", select(2, rp.release(files({ changelog = none }), "0.1.2", "2027-01-05")))
      local two = CHANGELOG .. "\n## Unreleased\n\n- old\n"
      assert.matches("it has 2", select(2, rp.release(files({ changelog = two }), "0.1.2", "2027-01-05")))
      local empty = CHANGELOG:gsub("### Fixed\n\n%- A fix%.\n\n", "")
      assert.matches("is empty", select(2, rp.release(files({ changelog = empty }), "0.1.2", "2027-01-05")))
    end)

    it("refuses a PKGBUILD without pkgver or pkgrel", function()
      local _, why = rp.release(files({ pkgbuild = "pkgname=vimado\npkgrel=1\n" }), "0.1.2", "2027-01-05")
      assert.matches("no pkgver=", why)
      _, why = rp.release(files({ pkgbuild = "x\npkgver=0.1.2\n" }), "0.1.2", "2027-01-05")
      assert.matches("no pkgrel=", why)
    end)
  end)

  describe("next (step 7)", function()
    local released = assert(rp.release(files(), "0.1.2", "2027-01-05"))

    it("puts -dev back and a new Unreleased above the release", function()
      local out = assert(rp.next(released, "0.1.3"))
      assert.are.equal("0.1.3-dev", rp.current(out.version))
      assert.truthy(out.changelog:find("# Changelog\n\n## Unreleased\n\n## 0.1.2 (2027-01-05)\n", 1, true))
      assert.truthy(out.pkgbuild:find("\npkgver=0.1.3\npkgrel=1\n", 1, true))
    end)

    it("leaves a tree release-prep takes again", function()
      local nxt = assert(rp.next(released, "0.1.3"))
      nxt.changelog = nxt.changelog:gsub("## Unreleased\n\n", "## Unreleased\n\n- Another fix.\n\n")
      assert.truthy(rp.release(nxt, "0.1.3", "2027-02-01"))
    end)

    it("refuses before the release, or a version not after it", function()
      assert.matches("run make release%-prep first", select(2, rp.next(files(), "0.1.3")))
      assert.matches("not after the release, 0.1.2", select(2, rp.next(released, "0.1.2")))
      assert.matches("not after the release", select(2, rp.next(released, "0.1.1")))
    end)

    it("refuses a changelog that has Unreleased already or lacks the release's section", function()
      local again = released.changelog:gsub("## 0.1.2", "## Unreleased\n\n## 0.1.2", 1)
      assert.matches("Unreleased' heading already", select(2, rp.next(files({
        version = released.version, changelog = again, pkgbuild = released.pkgbuild }), "0.1.3")))
      local _, why = rp.next(files({ version = released.version, pkgbuild = released.pkgbuild,
        changelog = "# Changelog\n\n## 0.1.1 (2026-12-29)\n" }), "0.1.3")
      assert.matches("no '## 0.1.2 %(YYYY%-MM%-DD%)' section", why)
    end)
  end)
end)
