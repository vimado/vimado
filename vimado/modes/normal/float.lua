-- vimado/modes/normal/float.lua — the float layer's keys (#736, epic #731).
-- Moves and resizes of the focused floating client without client mode:
-- ctrl+hjkl as client mode's z h j k l, alt+hjkl as its z H J K L (a ctrl
-- chord is case-blind, vimado/modal keyname), so their globals are
-- mod+ctrl+hjkl and mod+alt+hjkl (vimado/bindings.lua derives them). The layer commands sit under <C-w> (ADR 0016: no free root
-- key fits them, J is join lines): ^W tab the other layer (i3's focus
-- mode_toggle), ^W f / F the floating clients, ^W s / S the sticky ones,
-- ^W g / G gather, ^W z hide or show the line's floating clients. Client mode
-- keeps the precise moves (dock, grid, toggles). Pure; vimado/floater.lua
-- runs them (vimado/floatlayer.lua the which and where).
local M = {}

local DIRS = { h = "left", j = "down", k = "up", l = "right" }

function M.keys(cmd)
  local function times(ctx) return ctx.count or 1 end
  local kt = {}
  for key, dir in pairs(DIRS) do
    kt["Control+" .. key] = { function(ctx) return cmd.float_move(dir, times(ctx)) end,
      label = "move floating " .. dir, group = "client",
      row = "`^H` `^J` `^K` `^L`" }
    kt["Mod1+" .. key] = { function(ctx) return cmd.float_resize(dir, times(ctx)) end,
      label = "resize floating " .. dir, group = "client",
      row = "`M-h` `M-j` `M-k` `M-l`" }
  end
  kt["Control+h"].doc = "move the focused floating client left / down / up / right (`{n}`: n steps; tiled: "
    .. "nothing, a dock stays at its edge), as `z` `h` `j` `k` `l` without client mode"
  kt["Mod1+h"].doc = "resize the focused floating client: narrower / taller / shorter / wider (`{n}`: n steps), as `z` `H` `J` `K` `L` without client mode"
  local function step(name, sign, label, row, doc)
    return { function(ctx) return cmd[name](sign * times(ctx)) end, label = label, row = row, doc = doc }
  end
  local function call(name, label, row, doc)
    return { function() return cmd[name]() end, label = label, row = row, doc = doc }
  end
  local FS, SS, GG = "`^W` `f` / `F`", "`^W` `s` / `S`", "`^W` `g` / `G`"
  kt["Control+w"] = {
    Tab = call("float_layer", "focus other layer", "`^W` `tab`",
      "focus the other layer: from a floating client the last focused tiled one, from a tiled one the last "
        .. "floating one (i3's `focus mode_toggle`)"),
    f = step("float_cycle", 1, "next floating client", FS,
      "next / previous floating client on the screen (`{n}`: n on), tiled ones skipped"),
    F = step("float_cycle", -1, "previous floating client", FS),
    s = step("pin_cycle", 1, "next sticky client", SS,
      "next / previous sticky client on the screen, the pin board"),
    S = step("pin_cycle", -1, "previous sticky client", SS),
    g = call("float_gather", "gather floating clients", GG,
      "gather the line's floating clients that stray off the workarea back into it / also bring every other "
        .. "screen's floating clients to this line"),
    G = call("float_gather_all", "gather every screen's floating clients", GG),
    z = call("float_stash", "hide or show floating clients", "`^W` `z`",
      "hide the line's floating clients; again shows them (kept across a restart)"),
  }
  return kt
end

return M
