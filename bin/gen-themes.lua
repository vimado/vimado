-- bin/gen-themes.lua — docs/THEMES.md's theme tables from the palette.
-- Usage: lua5.3 bin/gen-themes.lua <doc> > <out> (make gen-themes / check-themes),
-- from the checkout root. Rewrites each block between
-- <!-- gen:themes:<skin>:start --> and <!-- gen:themes:<skin>:end -->; the prose
-- around them stays as written.
--
-- The ids and the main role colours (accent, bg, fg_1) come from
-- vimado/palette.lua (vimado/tokens.lua, generated); the skin from the id prefix,
-- the default from vimado/defaults.lua. A theme with no
-- docs/screens/theme-<id>.png is an error. The short descriptions are not in
-- the tokens: they live here, one per theme. Rows keep the order the doc has
-- them in; a new theme goes last in its skin.
local palette = require("vimado.palette")
local skin = require("vimado.skin")
local defaults = require("vimado.defaults")

local function fail(msg)
  io.stderr:write("gen-themes: ", msg, "\n")
  os.exit(1)
end

-- the short description after the id, as the doc writes it (the manga kanji
-- included). Not a token: a theme without one is an error.
local DESC = {
  ["manga-kami"] = "紙 newsprint",
  ["manga-yoru"] = "夜 indigo night",
  ["manga-yami"] = "闇 sumi night",
  ["manga-kuro"] = "黒 true black (OLED)",
  ["manga-shiro"] = "白 true white (print)",
  ["manga-sakura"] = "桜 blossom pink",
  ["nahui-midnight"] = "amber on near-black",
  ["nahui-paper"] = "amber on paper",
  ["nahui-vivid"] = "Atelier Forest, blue accent",
  ["nahui-vivid-light"] = "the same palette on light",
  ["nahui-aero"] = "Frutiger Aero glass, meadow wallpaper",
  ["nahui-vaporwave"] = "sunset pink and cyan, grid wallpaper",
}

-- the screenshot for a theme, and the check that it was captured
local function shot(id)
  local path = "docs/screens/theme-" .. id .. ".png"
  local f = io.open(path, "rb")
  if not f then fail(("%s is missing for theme %q (run bin/capture-ui.sh)"):format(path, id)) end
  f:close()
  return ("![%s](screens/theme-%s.png)"):format(id, id)
end

local function render(sk, ids)
  local head = { "theme", "screenshot", "accent", "bg", "fg" }
  local sep = {}
  for i, h in ipairs(head) do sep[i] = ("-"):rep(#h + 2) end
  local out = { "| " .. table.concat(head, " | ") .. " |", "|" .. table.concat(sep, "|") .. "|" }
  for _, id in ipairs(ids) do
    local t = palette.themes[id]
    local desc = DESC[id] or fail(("no description for theme %q"):format(id))
    local label = ("`%s` %s%s"):format(id, desc, id == defaults.theme and " (default)" or "")
    out[#out + 1] = ("| %s | %s | `%s` | `%s` | `%s` |"):format(label, shot(id), t.accent, t.bg, t.fg_1)
  end
  return out
end

-- ids ordered by the doc: rows keep their place, new themes go last (by id)
local path = arg[1] or error("usage: lua5.3 bin/gen-themes.lua <doc>")
local f = io.open(path) or fail("can't read " .. path)
local lines, rank, n = {}, {}, 0
for line in f:lines() do
  lines[#lines + 1] = line
  for id in line:gmatch("theme%-([%w-]+)%.png") do
    if not rank[id] then n = n + 1; rank[id] = n end
  end
end
f:close()

local ids = {}
for id in pairs(palette.themes) do ids[#ids + 1] = id end
table.sort(ids, function(a, b)
  local ra, rb = rank[a] or math.huge, rank[b] or math.huge
  if ra ~= rb then return ra < rb end
  return a < b
end)

local out, block, done = {}, nil, {}
for lineno, line in ipairs(lines) do
  local start = line:match("^<!%-%- gen:themes:([%w_-]+):start %-%->$")
  local stop = line:match("^<!%-%- gen:themes:([%w_-]+):end %-%->$")
  if start then
    if block then fail(("line %d: %s starts inside %s"):format(lineno, start, block)) end
    if not skin.traits[start] then fail(("line %d: unknown skin %q"):format(lineno, start)) end
    block = start
    out[#out + 1] = line
  elseif stop then
    if stop ~= block then fail(("line %d: %s ends outside its block"):format(lineno, stop)) end
    local group = {}
    for _, id in ipairs(ids) do
      if skin.of(id) == block then group[#group + 1] = id end
    end
    for _, l in ipairs(render(block, group)) do out[#out + 1] = l end
    out[#out + 1] = line
    done[block], block = true, nil
  elseif block then
    -- the old table: dropped, regenerated from the palette
  else
    out[#out + 1] = line
  end
end
if block then fail(block .. " has no end marker") end
for _, sk in ipairs(skin.NAMES) do
  if not done[sk] then fail(("no <!-- gen:themes:%s:start --> block in %s"):format(sk, path)) end
end
io.write(table.concat(out, "\n"), "\n")
