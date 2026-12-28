-- vimado/version.lua: the form of the version, and that a release has its CHANGELOG section
-- and its PKGBUILD.
local version = require("vimado.version")

-- has the changelog a "## X.Y.Z (YYYY-MM-DD)" heading for `v`?
local function has_section(changelog, v)
  for line in changelog:gmatch("[^\n]+") do
    local found = line:match("^## (%d+%.%d+%.%d+) %(%d%d%d%d%-%d%d%-%d%d%)$")
    if found == v then return true end
  end
  return false
end

describe("vimado.version", function()
  it("is X.Y.Z, with -dev between releases", function()
    assert.is_truthy(version:match("^%d+%.%d+%.%d+$") or version:match("^%d+%.%d+%.%d+%-dev$"))
  end)

  it("finds a release's dated section only", function()
    local log = "# Changelog\n\n## Unreleased\n\n## 0.1.0 (2027-01-02)\n\n## 0.0.9\n"
    assert.is_true(has_section(log, "0.1.0"))
    assert.is_false(has_section(log, "0.0.9"))
    assert.is_false(has_section(log, "0.2.0"))
  end)

  it("has a dated CHANGELOG section when it is a release", function()
    if version:match("%-dev$") then return end
    local f = assert(io.open("CHANGELOG.md"))
    local log = f:read("a")
    f:close()
    assert.is_true(has_section(log, version), "CHANGELOG.md has no '## " .. version .. " (YYYY-MM-DD)' section")
  end)

  -- the .deb takes it from version.lua, a PKGBUILD can't
  it("is the PKGBUILD's pkgver, without -dev", function()
    local f = assert(io.open("packaging/arch/PKGBUILD"))
    local pkgver = f:read("a"):match("\npkgver=(%S+)\n")
    f:close()
    assert.are.equal((version:gsub("%-dev$", "")), pkgver)
  end)
end)
