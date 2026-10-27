-- bin/gen-tokens.lua — tokens.json (vimado design system) -> vimado/tokens.lua.
-- Usage: lua5.3 bin/gen-tokens.lua < tokens.json > vimado/tokens.lua
-- (make gen-tokens). Loaded with dofile() it returns its functions instead,
-- so busted can test them.
local M = {}

local function hex(r, g, b) return string.format("#%02x%02x%02x", r, g, b) end
local function round(x) return math.floor(x + 0.5) end

-- a color string -> r, g, b, a (a in 0..1); nil if it isn't one
local function parse(v)
  local r, g, b = v:match("^#(%x%x)(%x%x)(%x%x)$")
  if r then return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16), 1 end
  local a
  r, g, b, a = v:match("^#(%x%x)(%x%x)(%x%x)(%x%x)$")
  if r then return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16), tonumber(a, 16) / 255 end
  r, g, b, a = v:match("^rgba%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*([%d.]+)%s*%)$")
  if r then return tonumber(r), tonumber(g), tonumber(b), tonumber(a) end
end

-- resolve every token of one theme to #rrggbb: follow {ref} aliases, and
-- pre-blend translucent washes over the theme's bg (Cairo gets no alpha;
-- same rule as palette.ansi_soft). Second result: the translucent tokens'
-- {r, g, b, a}, for consumers that blend over another ground (kitty: surface-0).
function M.resolve(tokens, theme)
  local raw = {}
  for _, t in ipairs(tokens) do raw[t.name] = t.value[theme] end
  local out, busy, rgba = {}, {}, {}

  local function get(name, from)
    if out[name] then return out[name] end
    local v = raw[name]
    if v == nil then error(("gen-tokens: %s.%s: unknown ref {%s}"):format(theme, from, name), 0) end
    if busy[name] then error(("gen-tokens: %s.%s: ref cycle"):format(theme, name), 0) end
    busy[name] = true
    local ref = v:match("^{([%w-]+)}$")
    local res
    if ref then
      res = get(ref, name)
      rgba[name] = rgba[ref]
    else
      local r, g, b, a = parse(v:lower())
      if not r then error(("gen-tokens: %s.%s: can't parse %q"):format(theme, name, v), 0) end
      if a < 1 then
        rgba[name] = { r, g, b, a }
        local br, bg, bb = parse(get("bg", name))
        r, g, b = round(r * a + br * (1 - a)), round(g * a + bg * (1 - a)), round(b * a + bb * (1 - a))
      end
      res = hex(r, g, b)
    end
    busy[name] = nil
    out[name] = res
    return res
  end

  for _, t in ipairs(tokens) do get(t.name) end
  return out, rgba
end

-- the whole tokens.json document -> Lua source for vimado/tokens.lua
function M.render(doc)
  local tokens = doc.color.tokens
  local lines = {
    "-- vimado/tokens.lua — AUTO-GENERATED from the vimado design system's tokens.json",
    "-- by bin/gen-tokens.lua (make gen-tokens). Do not edit. Pure data.",
    "return {",
    "  themes = {",
  }
  local translucent = {}
  for _, th in ipairs(doc.color.themes) do
    local res, rgba = M.resolve(tokens, th.id)
    translucent[#translucent + 1] = { id = th.id, rgba = rgba }
    lines[#lines + 1] = ("    [%q] = {"):format(th.id)
    lines[#lines + 1] = ("      name = %q,"):format(th.name)
    for _, t in ipairs(tokens) do
      lines[#lines + 1] = ("      %s = %q,"):format(t.name:gsub("-", "_"), res[t.name])
    end
    lines[#lines + 1] = "    },"
  end
  lines[#lines + 1] = "  },"
  -- the unblended {r, g, b, a} of each theme's translucent tokens
  lines[#lines + 1] = "  rgba = {"
  for _, th in ipairs(translucent) do
    lines[#lines + 1] = ("    [%q] = {"):format(th.id)
    for _, t in ipairs(tokens) do
      local c = th.rgba[t.name]
      if c then
        lines[#lines + 1] = ("      %s = { %d, %d, %d, %s },"):format(t.name:gsub("-", "_"), c[1], c[2], c[3], c[4])
      end
    end
    lines[#lines + 1] = "    },"
  end
  lines[#lines + 1] = "  },"
  lines[#lines + 1] = "}"
  return table.concat(lines, "\n") .. "\n"
end

local function main()
  local json = require("vimado.vendor.dkjson")
  local doc, _, err = json.decode(io.read("a"))
  if not doc then
    io.stderr:write("gen-tokens: bad JSON: ", tostring(err), "\n")
    os.exit(1)
  end
  local ok, src = pcall(M.render, doc)
  if not ok then
    io.stderr:write(tostring(src), "\n")
    os.exit(1)
  end
  io.write(src)
end

if arg and arg[0] and arg[0]:match("gen%-tokens%.lua$") then main() end
return M
