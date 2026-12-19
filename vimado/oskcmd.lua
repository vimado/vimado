-- vimado/oskcmd.lua — `osk = { cmd = ... }` (#466, ADR 0026): an external on-screen
-- keyboard run instead of vimado's own. The knob's check, which program it is, the
-- argv vimado starts it with (wvkbd: its colours and font from the tokens), and the
-- steps that show and hide it. vimado draws nothing then, so there is no vimado row.
-- Other keys of `osk` belong to vimado's own widget (#464): not checked here.
-- Pure; vimado/oskext.lua runs it.
local M = {}

local unpack = require("vimado.luacompat").unpack

M.tokens = require("vimado.tokens")

-- osk.cmd -> argv list (a bare program name or an argv), or nil + why
local function listed(cmd)
  if type(cmd) == "string" then
    if not cmd:match("%S") then return nil, "is empty" end
    if cmd:match("%s") then return nil, "is a string with spaces: give an argv list, like { \"wvkbd-mobintl\", \"-L\", \"300\" }" end
    return { cmd }
  end
  if type(cmd) ~= "table" or #cmd == 0 then return nil, "must be a program name or an argv list of strings" end
  local n = 0
  for _ in pairs(cmd) do n = n + 1 end
  if n ~= #cmd then return nil, "must be a plain list" end
  for _, a in ipairs(cmd) do
    if type(a) ~= "string" then return nil, "must be a list of strings" end
  end
  if not cmd[1]:match("%S") then return nil, "starts with an empty program name" end
  return cmd
end

-- config.osk -> nil or an error
function M.check(osk)
  if osk == nil then return nil end
  if type(osk) ~= "table" then return "'osk' must be a table, like { cmd = \"onboard\" }" end
  if osk.cmd == nil then return nil end
  local _, why = listed(osk.cmd)
  if why then return "'osk.cmd' " .. why end
end

-- the external keyboard's cmd as an argv; nil when vimado's own is meant
function M.cmd(osk)
  if type(osk) ~= "table" or osk.cmd == nil then return nil end
  return (listed(osk.cmd))
end

-- "onboard" | "wvkbd" | "other", by the program's basename (wvkbd-mobintl, wvkbd-deskintl, ...)
function M.kind(argv)
  local base = tostring(argv and argv[1] or ""):match("([^/]*)$")
  if base == "onboard" then return "onboard" end
  if base:match("^wvkbd") then return "wvkbd" end
  return "other"
end

function M.themes()
  local out = {}
  for id in pairs(M.tokens.themes) do out[#out + 1] = id end
  table.sort(out)
  return out
end

local function hex(th, name, id)
  local c = th[name] or error(("osk: %s: missing token %s"):format(id, name), 0)
  return (c:gsub("^#", ""))
end

-- wvkbd's flag -> token. --bg is the baseplate, --fg the key caps (special keys
-- one surface up), --text the labels, --press the pressed caps (an accent).
local WVKBD = {
  { "--bg", "surface_0" },
  { "--fg", "surface_2" },
  { "--fg-sp", "surface_3" },
  { "--text", "fg_1" },
  { "--text-sp", "fg_2" },
  { "--press", "accent" },
  { "--press-sp", "accent_hover" },
  { "--text-press", "accent_fg" },
  { "--text-press-sp", "accent_fg" },
}

-- does the user's argv already set `flag` (as `--bg x` or `--bg=x`)?
local function has(argv, flag)
  for _, a in ipairs(argv) do
    if a == flag or a:sub(1, #flag + 1) == flag .. "=" then return true end
  end
  return false
end

-- the argv vimado starts the keyboard with. wvkbd gets the colour flags from the theme and --fn from opts.font (a Pango string,
-- palette.fonts.mono); a flag the user's cmd sets itself is theirs. Onboard
-- takes its look from gsettings (vimado/onboard.lua), so its argv is the cmd.
function M.argv(osk, theme_id, opts)
  local base = M.cmd(osk)
  if not base then return nil end
  local out = { unpack(base) }
  if M.kind(base) ~= "wvkbd" then return out end
  local th = M.tokens.themes[theme_id] or error(("osk: unknown theme '%s'"):format(tostring(theme_id)), 0)
  for _, kv in ipairs(WVKBD) do
    if not has(base, kv[1]) then
      out[#out + 1] = kv[1]
      out[#out + 1] = hex(th, kv[2], theme_id)
    end
  end
  local font = opts and opts.font
  if font and not has(base, "--fn") then
    out[#out + 1] = "--fn"
    out[#out + 1] = font
  end
  return out
end

-- Onboard's own D-Bus interface (a session bus name, no vimado helper)
local ONBOARD_BUS = { "busctl", "--user", "call", "org.onboard.Onboard",
  "/org/onboard/Onboard/Keyboard", "org.onboard.Onboard.Keyboard" }

-- what showing / hiding means for a kind, as a step:
--   { signal = "USR2" }   signal the process vimado started
--   { argv = {...} }      run this
--   nil                   nothing known: start it to show, stop it to hide
local SIGNALS = { show = "USR2", hide = "USR1" }  -- wvkbd's
function M.step(kind, action)
  if action ~= "show" and action ~= "hide" then error("osk: action must be show or hide", 0) end
  if kind == "wvkbd" then return { signal = SIGNALS[action] } end
  if kind == "onboard" then
    local argv = { unpack(ONBOARD_BUS) }
    argv[#argv + 1] = action == "show" and "Show" or "Hide"
    return { argv = argv }
  end
  return nil
end

-- kill argv for a signal step and the pid
function M.kill_argv(step, pid)
  return { "kill", "-" .. step.signal, tostring(pid) }
end

return M
