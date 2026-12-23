-- vimado/modes/normal/tag.lua — the `t` leader, vivid's tag mode (#218, after
-- vivace/tag.moon): set the tag's layout, gap and master fill policy, move
-- tags to the next screen. One key then back to normal (vivid's stayed); a
-- count multiplies the gap step. Masters, columns and master width are
-- <C-w>. ADR 0016 adds t r (restore minimized), t n (new line) and t{n}
-- (view line n alongside). #219 adds the line's own edits: t c rename (the
-- palette's rename row), t i move it (vim's :m), t v pin it, t e explode it.
-- vivid's t d is dd and its client-mode z / o are >o (ADR 0016: one key).
-- #229 adds the line's paragraph: t p starts one here (or joins it to the one
-- above), t a{ink} inks it. #231 adds t z, vim's fold keys over lines
-- (vimado/linefold; root z is client mode). Pure.
local luacompat = require("vimado.luacompat")
local normal = require("vimado.modes.normal")

local M = {}

-- t a{letter} -> ink name (#229), in the row's order
M.INKS = {
  { "r", "red" }, { "g", "green" }, { "y", "yellow" }, { "b", "blue" },
  { "m", "magenta" }, { "c", "cyan" }, { "w", "white" }, { "k", "black" },
}

-- l{letter} -> awful.layout.suit name; tile letters name the master's side
M.LAYOUTS = {
  f = { "floating", "floating" },
  a = { "fair", "fair" },
  h = { "fair.horizontal", "fair, rows" },
  s = { "bsp", "bsp, split the focused" },
  c = { "scroll", "scroll, columns" },
  m = { "max", "max" },
  u = { "max.fullscreen", "fullscreen layout" },
  g = { "magnifier", "magnifier" },
  l = { "tile", "tile, master left" },
  r = { "tile.left", "tile, master right" },
  b = { "tile.top", "tile, master bottom" },
  t = { "tile.bottom", "tile, master top" },
}

function M.keys(cmd, shared)
  local function call(name, label, ...)
    local args = luacompat.pack(...)
    return { function() cmd[name](luacompat.unpack(args, 1, args.n)) end, label = label }
  end
  local function gap(sign, label)
    return { function(ctx) cmd.tag_gap(sign * (ctx.count or 1)) end, label = label }
  end
  local layouts = { label = "layout" }
  for letter, l in pairs(M.LAYOUTS) do layouts[letter] = call("tag_layout", l[2], l[1]) end
  local kt = {
    t = {
      label = "tag",
      -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272); more below
      row = "`t`",
      doc = "the [tag leader](#tag-leader): the tag's layout, gap and fill policy, tags to the next screen, new "
        .. "line, restore",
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
        -- #230, vivid's zt / zz / zb (z is client mode, ADR 0016)
        t = { function() return cmd.line_move("top") end, label = "move line to the top" },
        z = { function() return cmd.line_move("middle") end, label = "move line to the middle" },
        b = { function() return cmd.line_move("bottom") end, label = "move line to the bottom" },
      },
      -- #231: folds of lines, vim's z fold family; each returns its undo for u
      z = {
        label = "fold",
        F = { function(ctx) return cmd.fold_range({ line = true, count = ctx.count }) end, label = "fold lines" },
        o = { function() return cmd.fold("open") end, label = "open fold" },
        c = { function() return cmd.fold("close") end, label = "close fold" },
        a = { function() return cmd.fold("toggle") end, label = "toggle fold" },
        d = { function() return cmd.fold("delete") end, label = "delete fold" },
        E = { function() return cmd.fold_erase() end, label = "delete every fold" },
        R = { function() return cmd.fold_all(false) end, label = "open every fold" },
        M = { function() return cmd.fold_all(true) end, label = "close every fold" },
      },
      -- #229: paragraphs are runs of lines in one ink; both return their undo
      p = { function() return cmd.paragraph_toggle() end, label = "start or join paragraph" },
      a = { label = "paragraph ink" },
      e = {
        label = "explode line",
        c = { function() return cmd.explode("class") end, label = "explode by class" },
        n = { function() return cmd.explode("name") end, label = "explode by client name" },
        w = { function() return cmd.explode("client") end, label = "explode, one line per client" },
      },
    },
  }
  -- t z f{motion}: as an operator (vimado/modes/normal/operators.lua), every
  -- motion and text object; an unbound key cancels it
  local zf = normal.motion_keys(function(name, count, arg)
    return cmd.fold_range({ motion = name, count = count, arg = arg })
  end, shared)
  normal.merge(zf, normal.object_keys(function(name, count)
    return cmd.fold_range({ object = name, count = count })
  end))
  zf.label = "fold over"
  zf.patterns = zf.patterns or {}
  table.insert(zf.patterns, { ".*", function() end })
  kt.t.z.f = zf
  for _, e in ipairs(M.INKS) do
    local name = e[2]
    kt.t.a[e[1]] = { function() return cmd.paragraph_ink(name) end, label = name .. " paragraph" }
  end
  -- the line keys are digits: in a sub-state they are keys, not counts
  for i = 1, 9 do
    kt.t[tostring(i)] = call("toggle_tag", "view tag " .. i .. " alongside", i)
    kt.t.i[tostring(i)] = { function() return cmd.line_move("to", i) end, label = "move line to " .. i }
  end
  local t = kt.t
  local function row(r, doc, ...)
    for i, e in ipairs({ ... }) do
      e.row = r
      if i == 1 then e.doc = doc end
    end
  end
  local TILE = { l = true, r = true, b = true, t = true }
  local plain, tile = {}, {}
  for _, letter in ipairs({ "f", "a", "h", "m", "u", "g", "l", "r", "b", "t" }) do
    table.insert(TILE[letter] and tile or plain, layouts[letter])
  end
  row("`t l` + `f` `a` `h` `m` `u` `g`", "layout: floating / fair / fair rows / max / fullscreen / magnifier",
    luacompat.unpack(plain))
  row("`t l` + `l` `r` `b` `t`", "tile, the letter names the master's side: left / right / bottom / top",
    luacompat.unpack(tile))
  t["/"].doc = "toggle the master fill policy (expand / master width)"
  row("`t g i` / `t g d`", "gap +1 / −1 px at 96 dpi, scaled by the DPI (`3tgi`: +3)", t.g.i, t.g.d)
  t.s.doc = "move the tag to the next screen and follow it (multi-head)"
  t.o.doc = "move every other tag of this screen to the next one (multi-head)"
  t.n.doc = "new line: stay on an empty line, else go to an empty next line, else insert one below"
  t.r.doc = "restore the line's minimized client; with several, pick one in the palette (a gutter ghost cell's "
    .. "click restores one too)"
  t.c.doc = "rename the line: the palette opens on `rename `; type a name, or `enter` on the bare row to clear "
    .. "it (the master's class labels it again)"
  t.v.doc = "pin the line, or unpin it: a pinned line stays when its last client leaves (`dd` still takes it)"
  row("`t i j` / `t i k`", "move the line one down / up (`3tij`: three)", t.i.j, t.i.k)
  row("`t i t` / `t i z` / `t i b`", "move the line to the top / middle / bottom (vivid's `zt` / `zz` / `zb`); "
    .. "the palette's `:m {address}` moves it below a line, as vim's (`:m0`, `:m$`, `:m+1`, `:m-2`)",
    t.i.t, t.i.z, t.i.b)
  row("`t e c` / `t e n` / `t e w`", "explode the line: one line per class / per client title / per client, "
    .. "below it in order; the first group stays", t.e.c, t.e.n, t.e.w)
  local z = t.z
  z.f.row, z.f.doc = "`t z f{motion}` / `t z F`", "fold the lines a motion or text object covers, closed (vim's `zf`: "
    .. "`t z f j`, `t z f i p`); `t z F` folds n lines (`3tzF`). A closed fold is one line to `j` / `k`, `dd` and "
    .. "the bars; viewing a line inside it opens it"
  z.F.row = z.f.row
  row("`t z o` / `t z c` / `t z a`", "open / close / toggle the cursor line's fold (vim's `zo` / `zc` / `za`)",
    z.o, z.c, z.a)
  row("`t z d` / `t z E`", "delete the cursor line's fold / every fold; the lines stay (vim's `zd` / `zE`)", z.d, z.E)
  row("`t z R` / `t z M`", "open / close every fold (vim's `zR` / `zM`); the palette's `g/pat/fold` folds the "
    .. "lines a pattern matches", z.R, z.M)
  t.p.doc = "a paragraph (a run of lines in one ink) starts at this line, the rest of it in a fresh ink; on a "
    .. "paragraph's first line, join it to the one above"
  local inks = {}
  for i, e in ipairs(M.INKS) do inks[i] = t.a[e[1]] end
  row("`t a` + `r` `g` `y` `b` `m` `c` `w` `k`", "ink the paragraph red / green / yellow / blue / magenta / cyan / "
    .. "white / black (a neighbour's ink joins the two)", luacompat.unpack(inks))
  local view, move = {}, {}
  for i = 1, 9 do
    view[i], move[i] = t[tostring(i)], t.i[tostring(i)]
  end
  row("`t 1` … `t 9`", "view line n alongside this one", luacompat.unpack(view))
  row("`t i` + `1` … `9`", "move the line to line n (vim's `:m`; past the end: last)", luacompat.unpack(move))
  return kt
end

return M
