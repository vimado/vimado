-- vimado/xkb.lua — keyboard layout groups from awesome.xkb_get_group_names()
-- (#82): which layouts are loaded and which comes next. Pure.
local X = {}

-- symbols components that are not layouts: the base geometry, key packs and
-- xkb options. A deny-list: layouts are open-ended (us, es, latam, custom
-- files), options are a short fixed set of rule files.
local NOT_LAYOUT = {}
for w in ([[pc inet group terminate ctrl capslock caps altwin compose level2 level3
  level5 keypad kpdl shift eurosign rupeesign nbsp srvr_ctrl apl grp_led japan
  korean esperanto solaris parens empty lv3 lv5 misc nokiarx51 olpc macintosh_vndr
  sun_vndr scrolllock numpad grab]]):gmatch("%S+") do NOT_LAYOUT[w] = true end

-- "pc+us+es(nodeadkeys):2+inet(evdev)+group(alt_shift_toggle)" -> { "us", "es" }, 2
-- One label per group, indexed by xkb group + 1, and the group count (the
-- highest index seen). Keyed by group, not compacted: callers index it with
-- the live group, so a group whose label was filtered out stays a hole
-- (nil) instead of shifting the others. The variant is dropped (two variants
-- of one layout read alike: rare, and the chip has room for the name only);
-- a vendor path (sun_vndr/us) keeps its file name.
function X.groups(names)
  local out, n = {}, 0
  for part in tostring(names or ""):gmatch("[^+]+") do
    local name = part:match("^[^(:]*"):match("([%w_%-]+)$")
    local idx = tonumber(part:match(":(%d+)$")) or 1
    if name and not NOT_LAYOUT[name] and not out[idx] then
      out[idx] = name
      if idx > n then n = idx end
    end
  end
  return out, n
end

-- the 0-based group after `current` among n groups
function X.next(current, n)
  if n < 1 then return 0 end
  return (current + 1) % n
end

return X
