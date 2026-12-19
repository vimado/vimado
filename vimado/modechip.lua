-- vimado/modechip.lua — the bar's mode chip look per skin (components/Modal,
-- Bar; #159). Fed by the "vimado::modal" signal's info (vimado/modes.lua). Pure.
-- The word always carries the mode: the colour is a mark, never the only cue.
-- manga's bar takes no hue at 3:1, so there the chip is inverted like the
-- Agent chip's, with the mode colour as a rule.
local C = {}
local skin_strings = require("vimado.skin")

-- mode name -> role token; a mode registered under another name takes normal's
local KNOWN = { normal = true, visual = true, client = true, media = true, pointer = true }

function C.color(mode, role)
  return role["mode_" .. (KNOWN[mode] and mode or "normal")]
end

-- info: M.info() of vimado/modes.lua, or nil / { mode } (no mode holds), or
-- { recording = "a" } (a macro records in insert, #281: the chip says so).
-- -> { word, idle = true } with no mode (nil, {} or a bare info), or { word, pending, color, name_fg, pending_fg, bg, rule }
-- (bg/rule: manga's chip, nil on nahui, whose rule is `color` under the word).
-- A recording shows as vim's: "rec @a" after the pending keys.
function C.style(info, skin, role)
  -- no mode: the idle word in muted ink, so the fixed-width chip never leaves a gap (#581)
  if not info then return { word = skin_strings.text(skin, "mode_idle"), color = nil, name_fg = role.fg_3, idle = true } end
  local rec = info.recording and ("rec @" .. info.recording) or nil
  local word, pending
  if info.mode then
    word = tostring(info.mode_label or info.mode)
    if skin ~= "manga" then word = word:sub(1, 1):upper() .. word:sub(2) end
    pending = info.pending
    if pending == "" then pending = nil end
    if rec then pending = pending and (pending .. " " .. rec) or rec end
  elseif rec then
    word = rec
  else
    return C.style(nil, skin, role)
  end
  local color = C.color(info.mode, role)
  if skin == "manga" then
    return { word = word, pending = pending, color = color, name_fg = role.wibar_bg, pending_fg = role.wibar_bg,
             bg = role.wibar_fg, rule = color }
  end
  return { word = word, pending = pending, color = color, name_fg = role.fg_1, pending_fg = role.fg_3 }
end

-- The focused screen's top bar while a mode holds (Bar card's mode edge, #518):
-- nil (no mode: the bar as it was), or { color, rule }. nahui takes the #158
-- top-edge gradient in the mode's ink (vimado/wibar_gradient.lua edge_stops); manga,
-- whose bar takes no hue at 3:1, a `rule` px (96-dpi) rule along the bottom.
-- Only the mode picks it: a key typed in the mode never changes it.
C.BAR_RULE = 3
function C.bar_style(info, skin, role)
  if not (info and info.mode) then return nil end
  local color = C.color(info.mode, role)
  if skin == "manga" then return { color = color, rule = C.BAR_RULE } end
  return { color = color }
end

-- the strings the chip's fixed width must hold (#581): every mode word as the
-- skin writes it, plus the longest pending line the chip shows beside one
-- (a count, keys and a recording). The bar pads to the widest, so a mode
-- enter / exit never relayouts it. Separate from the bar's mode tint (#518).
C.PENDING_SAMPLE = "12dd rec @a"
function C.words(labels, skin)
  local out = {}
  for i, l in ipairs(labels) do
    l = tostring(l)
    out[i] = skin == "manga" and l or (l:sub(1, 1):upper() .. l:sub(2))
  end
  out[#out + 1] = skin_strings.text(skin, "mode_idle")
  return out
end

-- the "vimado::modal" event -> the info the chip shows (nil = no chip)
-- recording: the macro register recording (vimado::macro, #281), or nil
function C.from_event(event, info, recording)
  if event == "exit" then return recording and { recording = recording } or nil end
  return info
end

return C
