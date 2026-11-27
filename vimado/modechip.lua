-- vimado/modechip.lua — the bar's mode chip look per skin (components/Modal,
-- Bar; #159). Fed by the "vimado::modal" signal's info (vimado/modes.lua). Pure.
-- The word always carries the mode: the colour is a mark, never the only cue.
-- manga's bar takes no hue at 3:1, so there the chip is inverted like the
-- Agent chip's, with the mode colour as a rule.
local C = {}

-- mode name -> role token; a mode registered under another name takes normal's
local KNOWN = { normal = true, visual = true, client = true, media = true, pointer = true }

function C.color(mode, role)
  return role["mode_" .. (KNOWN[mode] and mode or "normal")]
end

-- info: M.info() of vimado/modes.lua, or nil / { mode } (no mode holds).
-- -> nil (no chip), or { word, pending, color, name_fg, pending_fg, bg, rule }
-- (bg/rule: manga's chip, nil on nahui, whose rule is `color` under the word)
function C.style(info, skin, role)
  if not info or not info.mode then return nil end
  local word = tostring(info.mode_label or info.mode)
  if skin ~= "manga" then word = word:sub(1, 1):upper() .. word:sub(2) end
  local pending = info.pending
  if pending == "" then pending = nil end
  local color = C.color(info.mode, role)
  if skin == "manga" then
    return { word = word, pending = pending, color = color, name_fg = role.wibar_bg, pending_fg = role.wibar_bg,
             bg = role.wibar_fg, rule = color }
  end
  return { word = word, pending = pending, color = color, name_fg = role.fg_1, pending_fg = role.fg_3 }
end

-- the "vimado::modal" event -> the info the chip shows (nil = no chip)
function C.from_event(event, info)
  if event == "exit" then return nil end
  return info
end

return C
