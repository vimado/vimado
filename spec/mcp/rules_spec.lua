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
  -- Gio/GLib file writes (reads, like session.lua's enumerate, stay fine)
  -- (Gio's methods take a cancellable: t:delete(fallback) is a tag, f:delete(nil) a file)
  { "replace_contents", "a Gio write" }, { ":replace%s*%(%s*nil", "a Gio write" },
  { ":create%s*%(%s*[%w.]*FileCreateFlags", "a Gio write" }, { "append_to", "a Gio write" },
  { ":delete%s*%(%s*nil", "a Gio write" },
  { ":savev%s*%(", "a pixbuf write" }, { "mkdir_with_parents", "a GLib write" },
  { "file_set_contents", "a GLib write" }, { "make_directory", "a Gio write" },
}

-- the dev tier's writes, all at fixed per-display paths, never a path from
-- the agent: vimado_restart's overlay (transport.overlay_path, read back only
-- when nested) and screenshot_diff's captures (transport.diff_dir)
local EXCEPT = { ["vimado/mcp/tools/dev.lua"] = { ["os.remove"] = true, ["a Gio write"] = true,
  ["a pixbuf write"] = true, ["a GLib write"] = true } }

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
          local allowed = EXCEPT[path] and EXCEPT[path][f[2]]
          assert.is_truthy(read_only or allowed, ("%s uses %s: %s"):format(path, f[2], hit))
        end
      end
    end)
  end

  it("catches what it bans", function()
    local bad = 'io.open(p, "w") os.execute("x") awful.spawn("sh -c x") load("x") f:replace_contents(s) f:delete(nil) t:delete(t2)'
    local n = 0
    for _, f in ipairs(FORBIDDEN) do
      for hit in bad:gmatch(f[1]) do
        if not (f[2] == "io.open" and hit:match(",%s*\"r\"%s*%)$")) then n = n + 1 end
      end
    end
    assert.are.equal(6, n)
  end)
end)
