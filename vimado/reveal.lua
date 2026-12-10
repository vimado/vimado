-- vimado/reveal.lua — raise the bars (wibar, aux bar) over fullscreen clients
-- while something asks for them (#328): a modal mode holds ("modal"), and
-- zen mode (#331) adds its own reason. Awesome 4.3 stacks ontop drawins above
-- every client layer, fullscreen included, so a reveal only flips each bar's
-- `ontop`: no focus, fullscreen or geometry change. Pure;
-- vimado/revealer.lua applies it.
local R = {}

function R.new() return { reasons = {} } end

function R.active(st) return next(st.reasons) ~= nil end

-- each returns whether active() changed
function R.hold(st, reason)
  local was = R.active(st)
  st.reasons[reason] = true
  return not was
end

function R.release(st, reason)
  local was = R.active(st)
  st.reasons[reason] = nil
  return was and not R.active(st)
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

return R
