-- vimado/modes/normal/tag.lua — the `t` leader, vivid's tag mode (#218, after
-- vivace/tag.moon): set the tag's layout, gap and master fill policy, move
-- tags to the next screen. One key then back to normal (vivid's stayed); a
-- count multiplies the gap step. Masters, columns and master width are
-- <C-w>. ADR 0016 adds t r (restore minimized), t n (new line) and t{n}
-- (view line n alongside). #219 adds the line's own edits: t c rename (the
-- palette's rename row), t i move it (vim's :m), t v pin it, t e explode it.
-- vivid's t d is dd and its client-mode z / o are >o (ADR 0016: one key).
-- Pure.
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
      -- #219: the line itself. Moves and explodes return their undo for u.
      c = call("rename_line", "rename line"),
      v = call("pin_line", "pin or unpin line"),
      i = {
        label = "move line",
        j = { function(ctx) return cmd.line_move("down", ctx.count or 1) end, label = "move line down" },
        k = { function(ctx) return cmd.line_move("up", ctx.count or 1) end, label = "move line up" },
      },
      e = {
        label = "explode line",
        c = { function() return cmd.explode("class") end, label = "explode by class" },
        n = { function() return cmd.explode("name") end, label = "explode by client name" },
        w = { function() return cmd.explode("client") end, label = "explode, one line per client" },
      },
    },
  }
  -- the line keys are digits: in a sub-state they are keys, not counts
  for i = 1, 9 do
    kt.t[tostring(i)] = call("toggle_tag", "view tag " .. i .. " alongside", i)
    kt.t.i[tostring(i)] = { function() return cmd.line_move("to", i) end, label = "move line to " .. i }
  end
  return kt
end

return M
