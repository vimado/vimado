-- vimado/layoutcell.lua — the bar's layout cell as a glyph alone (#791, FullGutter
-- card 3B): its tooltip text and its fixed width. Pure; vimado/wibar.lua measures
-- the glyphs (compat.fit) and draws it.
local C = {}

-- the key that steps to the next layout, spelled as the user would press it
-- ("mod+space"), from the installed bindings (vimado.bindings.installed, so a
-- `keys` override shows); nil when it is unbound.
function C.key(installed, modkey)
  for _, b in ipairs(installed or {}) do
    if b.mode == "normal" and not b.user and not b.prefix and b.keys and #b.keys == 1 and b.keys[1] == "space"
        and b.id == "next layout" then
      local out = {}
      for i, m in ipairs(b.mods or {}) do
        out[i] = m == modkey and "mod" or (m == "Control" and "ctrl" or m:lower())
      end
      out[#out + 1] = tostring(b.key)
      return table.concat(out, "+")
    end
  end
  return nil
end

-- "master · mod+space"; the name alone when the key is unbound
function C.tip(name, key)
  return key and (name .. " · " .. key) or name
end

-- the cell's drawn width: the widest glyph and a pad a side, never under hit_min (#674)
function C.width(widest, pad, hit_min)
  return math.max(math.ceil(widest) + 2 * pad, hit_min)
end

return C
