-- bin/capture-ui.sh against a PATH of stubs: a missing program is named before anything starts

local TOOLS = { "Xephyr", "awesome", "xdotool", "magick", "kitty", "nvim", "htop", "hostname", "git" }

local function sh(cmd)
  local p = assert(io.popen(cmd))
  local out = p:read("*a")
  p:close()
  return out
end

local function read(path)
  local f = assert(io.open(path))
  local s = f:read("*a")
  f:close()
  return s
end

describe("bin/capture-ui.sh", function()
  local dir
  before_each(function()
    dir = sh("mktemp -d"):gsub("%s+$", "")
    os.execute(("ln -s \"$(command -v bash)\" \"$(command -v dirname)\" %s"):format(dir))
    for _, t in ipairs(TOOLS) do os.execute(("ln -s /bin/true %s/%s"):format(dir, t)) end
  end)
  after_each(function() os.execute("rm -r " .. dir) end)

  it("names each program it misses", function()
    for _, t in ipairs(TOOLS) do
      os.execute(("mv %s/%s %s/away"):format(dir, t, dir))
      local out = sh(("env -i PATH=%s DISPLAY=:none VIMADO_CAPTURE_BUS=1 bash bin/capture-ui.sh 2>&1"):format(dir))
      os.execute(("mv %s/away %s/%s"):format(dir, dir, t))
      assert.are.equal("capture-ui: missing dependency: " .. t .. "\n", out)
    end
  end)

  it("lists them in its header and in CONTRIBUTING.md", function()
    local header = read("bin/capture-ui.sh"):match("\n# Requires(.-)\nset ")
    local row = read("CONTRIBUTING.md"):match("\n(| xdotool[^\n]*bin/capture%-ui%.sh[^\n]*)")
    for _, t in ipairs({ "xdotool", "magick", "kitty", "nvim", "htop", "hostname" }) do
      assert.is_truthy(header:find(t, 1, true), t .. " in the header")
      assert.is_truthy(row:find(t, 1, true), t .. " in CONTRIBUTING.md")
    end
  end)
end)
