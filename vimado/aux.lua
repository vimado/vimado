-- vimado/aux.lua — aux side wibar variant for a screen size. Pure.
-- Mirrors the mockup's @container awm queries (styles.css): the bar is a
-- 32px left column, compacted by screen height, and a bottom row in portrait.
local A = {}

function A.mode(w, h)
  if h > w then
    return { orient = "horizontal", compact = false, names = true, sys = true }
  end
  return {
    orient  = "vertical",
    compact = h < 860,
    names   = h >= 720,
    sys     = h >= 540,
  }
end

function A.same_mode(a, b)
  if not (a and b) then return false end
  return a.orient == b.orient and a.compact == b.compact
     and a.names == b.names and a.sys == b.sys
end

-- The "active" tag among the viewed ones. AwesomeWM's s.selected_tag is just
-- the lowest selected index, so viewing tag 1 alongside tag 4 would make 1
-- active; the mockup keeps 4 (activeTag) and treats 1 as an extra.
function A.primary(prev, selected)
  for _, t in ipairs(selected) do
    if t == prev then return prev end
  end
  return selected[1]
end

-- Is the manga tasklist worth drawing? `minimized` = one bool per client on the
-- viewed tags. With one client it repeats the titlebar (#168), so hide below
-- `min` clients; min 0 always shows it. A minimized client keeps it shown: the
-- tasklist is the only way back for it.
function A.tasklist_shown(min, minimized)
  if min <= 0 or #minimized >= min then return true end
  for _, m in ipairs(minimized) do if m then return true end end
  return false
end

-- primary for a screen-like table, remembered on it between calls
function A.primary_tag(s)
  s.manga_primary = A.primary(s.manga_primary, s.selected_tags)
  return s.manga_primary
end

-- the client with X window `id` (somewm: client id, vimado.compat.client_id),
-- or nil (reads the client global at call time)
function A.client_by_window(id)
  local client_id = require("vimado.compat").client_id
  for _, c in ipairs(client.get()) do
    if client_id(c) == id then return c end
  end
end

return A
