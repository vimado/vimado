-- packaging/: every program in docs/ASSETS.md's table is a dependency of both packages, at its tier.
local function read(path)
  local f = assert(io.open(path))
  local text = f:read("a")
  f:close()
  return text
end

-- the "Programs" table's rows: { arch, ubuntu, tier }
local function programs()
  local rows = {}
  local section = read("docs/ASSETS.md"):match("\n## Programs\n(.-)\n## ")
  for line in section:gmatch("[^\n]+") do
    local arch, ubuntu, tier = line:match("^| [^|]+ | .+ | `([^`]+)` | `([^`]+)` | ([^|]+) |$")
    if arch then rows[#rows + 1] = { arch = arch, ubuntu = ubuntu, tier = tier } end
  end
  return rows
end

-- a control field's packages as a set
local function field(control, name)
  local set = {}
  for pkg in (control:match("\n" .. name .. ": (.-)\n%S")):gmatch("[^%s,]+") do set[pkg] = true end
  return set
end

describe("the packages' dependencies", function()
  local rows = programs()
  local control = read("packaging/debian/control")
  local recommends, suggests = field(control, "Recommends"), field(control, "Suggests")

  it("reads the programs table", function()
    assert.is_true(#rows > 20)
  end)

  it("has every program as an optdepends of the Arch package", function()
    local pkgbuild = read("packaging/arch/PKGBUILD")
    for _, row in ipairs(rows) do
      assert.is_truthy(pkgbuild:find("[\"']" .. row.arch:gsub("%p", "%%%0") .. ": "), row.arch)
    end
  end)

  it("recommends the core programs and suggests the others in the .deb", function()
    for _, row in ipairs(rows) do
      -- nvidia-utils-<driver version>: no one package to name
      if not row.ubuntu:find("<", 1, true) then
        assert.is_true((row.tier == "core" and recommends or suggests)[row.ubuntu] or false, row.ubuntu)
      end
    end
  end)

  it("says in README.Debian what each one is for", function()
    local readme = read("packaging/debian/README.Debian")
    for _, set in ipairs({ recommends, suggests }) do
      for pkg in pairs(set) do
        assert.is_truthy(readme:find("\n  " .. pkg:gsub("%p", "%%%0") .. "  +%S"), pkg)
      end
    end
  end)
end)
