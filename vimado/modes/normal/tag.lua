-- vimado/modes/normal/tag.lua — the `t` leader, vivid's tag mode (#218, after
-- vivace/tag.moon): set the tag's layout, gap and master fill policy, move
-- tags to the next screen. One key then back to normal (vivid's stayed); a
-- count multiplies the gap step. Masters, columns and master width are
-- <C-w>. ADR 0016 adds t r (restore minimized), t n (new line) and t{n}
-- (view line n alongside). Pure.
local M = {}

-- l{letter} -> awful.layout.suit name; tile letters name the master's side
M.LAYOUTS = {
  f = { "floating", "floating" },
  a = { "fair", "fair" },
  h = { "fair.horizontal", "fair, rows" },
  m = { "max", "max" },
  u = { "max.fullscreen", "fullscreen layout" },
  g = { "magnifier", "magnifier" },
  l = { "tile", "tile, master left" },
  r = { "tile.left", "tile, master right" },
  b = { "tile.top", "tile, master bottom" },
  t = { "tile.bottom", "tile, master top" },
}

function M.keys(cmd)
  local function call(name, label, ...)
    local args = table.pack(...)
    return { function() cmd[name](table.unpack(args, 1, args.n)) end, label = label }
  end
  local function gap(sign, label)
    return { function(ctx) cmd.tag_gap(sign * (ctx.count or 1)) end, label = label }
  end
  local layouts = { label = "layout" }
  for letter, l in pairs(M.LAYOUTS) do layouts[letter] = call("tag_layout", l[2], l[1]) end
  local kt = {
    t = {
      label = "tag",
      l = layouts,
      ["/"] = call("tag_fill_policy", "toggle master fill policy"),
      g = { label = "gap", i = gap(1, "wider gap"), d = gap(-1, "narrower gap") },
      s = call("tag_to_screen", "tag to next screen"),
      o = call("tags_away", "other tags to next screen"),
      -- the line's own business (ADR 0016): a minimized client back, a new
      -- line (ADR 0015), line n viewed alongside this one
      r = call("restore", "restore minimized"),
      n = call("new_line", "new line"),
    },
  }
  -- the line keys are digits: in a sub-state they are keys, not counts
  for i = 1, 9 do
    kt.t[tostring(i)] = call("toggle_tag", "view tag " .. i .. " alongside", i)
  end
  return kt
end

return M
