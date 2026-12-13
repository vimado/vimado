-- vimado/reveal.lua — raise the bars (wibar, gutter) over fullscreen clients
-- while something asks for them (#328): a modal mode holds ("modal"). In zen
-- mode (#331) the bars are hidden and the same reasons show them, plus a
-- hover on the screen edge ("edge", held for one screen). Awesome 4.3 stacks
-- ontop drawins above every client layer, fullscreen included, so outside
-- zen a reveal only flips each bar's `ontop`: no focus, fullscreen or
-- geometry change. Pure; vimado/revealer.lua applies it.
local R = {}

function R.new() return { reasons = {} } end

-- whether a reason holds; sid: only those for that screen (global reasons
-- count everywhere)
function R.active(st, sid)
  for _, where in pairs(st.reasons) do
    if sid == nil or where == true or where[sid] then return true end
  end
  return false
end

-- each returns whether active() changed; sid scopes the reason to a screen
function R.hold(st, reason, sid)
  local was = R.active(st)
  if sid == nil then
    st.reasons[reason] = true
  else
    local where = st.reasons[reason]
    if where ~= true then
      where = where or {}
      where[sid] = true
      st.reasons[reason] = where
    end
  end
  return not was
end

function R.release(st, reason, sid)
  local was = R.active(st)
  local where = st.reasons[reason]
  if sid == nil or where == true then
    st.reasons[reason] = nil
  elseif where then
    where[sid] = nil
    if next(where) == nil then st.reasons[reason] = nil end
  end
  return was and not R.active(st)
end

-- the screens a screen-scoped reason holds for, sorted
function R.screens(st, reason)
  local where, out = st.reasons[reason], {}
  if type(where) == "table" then
    for sid in pairs(where) do out[#out + 1] = sid end
    table.sort(out)
  end
  return out
end

-- whether a screen's bars show: in zen any reason for it reveals them;
-- outside zen only a modal mode raises them, and only with modal.reveal
-- (raise_modal)
function R.revealed(st, sid, zen, raise_modal)
  for reason, where in pairs(st.reasons) do
    if where == true or where[sid] then
      if zen or (reason == "modal" and raise_modal) then return true end
    end
  end
  return false
end

-- one bar on a screen: (zen, revealed, own) -> visible, raise, struts. own:
-- the bar's own visibility (a gutter hidden by Zb stays hidden). Zen hides
-- it and a reveal lays it over the clients (raised, no struts: they keep the
-- room); outside zen a reveal only raises it
function R.look(zen, revealed, own)
  if not zen then return own, revealed, true end
  return own and revealed, true, false
end

-- whether a bar look raises really rises: (up, struts) from look, somewm,
-- fullscreen (a client fills the bar's screen). somewm lays an ontop wibar
-- outside the bars' flow, so its workarea loses the bar's room (#432): there
-- a bar that keeps its struts rises only over a fullscreen client, the one
-- case it is for
function R.raise(up, struts, somewm, fullscreen)
  if somewm and struts and not fullscreen then return false end
  return up
end

-- one bar: (active, saved, ontop) -> ontop, saved. Active raises it and keeps
-- the bar's own value from the first raise; inactive puts that value back
function R.bar(active, saved, ontop)
  if active then
    if saved == nil then saved = ontop end
    return true, saved
  end
  if saved ~= nil then return saved, nil end
  return ontop, nil
end

-- the hover strip along a hidden bar's side of the screen: geo (screen
-- geometry), side ("top" | "bottom" | "left" | "right"), thick px -> rect
function R.edge(geo, side, thick)
  if side == "top" then return { x = geo.x, y = geo.y, width = geo.width, height = thick } end
  if side == "bottom" then
    return { x = geo.x, y = geo.y + geo.height - thick, width = geo.width, height = thick }
  end
  if side == "left" then return { x = geo.x, y = geo.y, width = thick, height = geo.height } end
  return { x = geo.x + geo.width - thick, y = geo.y, width = thick, height = geo.height }
end

-- whether the point is in any of the rects (the revealed bars, the edges)
function R.inside(rects, x, y)
  for _, r in ipairs(rects) do
    if x >= r.x and x < r.x + r.width and y >= r.y and y < r.y + r.height then return true end
  end
  return false
end

return R
