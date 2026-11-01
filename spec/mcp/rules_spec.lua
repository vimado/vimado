-- ADR 0004's rules for what an agent can reach, as a scan of every tool and
-- resource source: no eval, no shell, no file writes (the agent can't write
-- config.lua or anything else). Tool names are checked in policy_spec.
local SOURCES = { "vimado/mcp/resources.lua" }
for _, mod in ipairs(require("vimado.mcp").TOOLS) do SOURCES[#SOURCES + 1] = "vimado/mcp/tools/" .. mod .. ".lua" end

local FORBIDDEN = {
  { "%f[%w_]load%s*%(", "load()" }, { "loadstring", "loadstring" }, { "loadfile", "loadfile" },
  { "dofile", "dofile" }, { "os%.execute", "os.execute" }, { "io%.popen", "io.popen" },
  { "os%.remove", "os.remove" }, { "os%.rename", "os.rename" }, { "with_shell", "a shell spawn" },
  { "spawn[%w_.]*%s*%(%s*[\"'%[]", "a string command spawn" },
  { "io%.open%s*%b()", "io.open" },  -- checked below: read mode only
  { "io%.output", "io.output" }, { "io%.lines", "io.lines" },
}

local function read(path)
  local f = assert(io.open(path, "r"))
  local s = f:read("a")
  f:close()
  -- comments may name what they avoid
  return (s:gsub("%-%-[^\n]*", ""))
end

describe("mcp rules (ADR 0004)", function()
  for _, path in ipairs(SOURCES) do
    it(path .. ": no eval, shell or file writes", function()
      local src = read(path)
      for _, f in ipairs(FORBIDDEN) do
        for hit in src:gmatch(f[1]) do
          local read_only = f[2] == "io.open" and hit:match(",%s*\"r\"%s*%)$")
          assert.is_truthy(read_only, ("%s uses %s: %s"):format(path, f[2], hit))
        end
      end
    end)
  end

  it("catches what it bans", function()
    local bad = 'io.open(p, "w") os.execute("x") awful.spawn("sh -c x") load("x")'
    local n = 0
    for _, f in ipairs(FORBIDDEN) do
      for hit in bad:gmatch(f[1]) do
        if not (f[2] == "io.open" and hit:match(",%s*\"r\"%s*%)$")) then n = n + 1 end
      end
    end
    assert.are.equal(4, n)
  end)
end)
