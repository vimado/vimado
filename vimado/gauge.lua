-- vimado/gauge.lua — the OSD's level maths and look (#83): volume and brightness
-- levels parsed from command output, and the design's Progress component per
-- skin. Pure: no AwesomeWM requires.
local G = {}

-- a whole percent in 0..100; nil stays nil (unreadable)
function G.clamp(n)
  if type(n) ~= "number" then return nil end
  return math.max(0, math.min(100, math.floor(n + 0.5)))
end

-- media.VOLUME_STATE output: pamixer's "<n>\n<true|false>", or amixer's
-- "[60%] [on]" lines. Both can be present (pamixer --get-mute exits 1 when
-- unmuted, so the amixer fallback runs too): pamixer wins, as it does for
-- the change itself. -> { level, muted } or nil
function G.volume(out)
  if type(out) ~= "string" then return nil end
  local n, mute = out:match("^%s*(%d+)%s*\n%s*(%a+)")
  if n then return { level = G.clamp(tonumber(n)), muted = mute == "true" } end
  local pct = out:match("%[(%d+)%%%]")
  if not pct then return nil end
  return { level = G.clamp(tonumber(pct)), muted = out:find("%[off%]") ~= nil }
end

-- `brightnessctl -m`: "device,class,current,NN%,max" -> NN, or nil without
-- a backlight device (brightnessctl prints an error instead)
function G.brightness(out)
  if type(out) ~= "string" then return nil end
  return G.clamp(tonumber(out:match("^[^,\n]*,[^,\n]*,%d+,(%d+)%%,")))
end

-- the design's OSD card (components/OSD): a Progress (bundle.css
-- --wm-progress-*) in the Notification frame, in 96-dpi px for the caller to
-- scale. manga: name above a 14px bordered paper track filled in ink, readout
-- right of it, 2px frame, 4px hard float shadow. nahui: name and readout above
-- a 6px surface-0 pill filled in accent, 1px frame; its float shadow is soft,
-- which needs a compositor, so none. Frame: surface-4 on border-strong. Name
-- fg-1, readout fg-2 (Progress's fg-3 is 2.5:1 on nahui-midnight surface-4);
-- muted fills in fg-3 (3:1+ on the track in every theme).
local STYLE = {
  manga = function(r) return {
    track_h = 14, track = r.bg, border = r.fg_1, border_w = 1.5, fill = r.fg_1,
    pill = false, name_above = true, shadow = 4, frame_w = 2,
  } end,
  nahui = function(r) return {
    track_h = 6, track = r.surface_0, border = r.border_subtle, border_w = 1, fill = r.accent,
    pill = true, name_above = false, shadow = 0, frame_w = 1,
  } end,
}

function G.style(skin, role)
  local f = STYLE[skin]
  if not f then error(("vimado.gauge: unknown skin %q"):format(tostring(skin)), 2) end
  local st = f(role)
  st.fill_muted, st.frame, st.bg, st.name_fg, st.value_fg = role.fg_3, role.border_strong, role.surface_4, role.fg_1, role.fg_2
  return st
end

return G
