-- spec/tutor/integration/keys.lua — every tutor lesson's solution as lines
-- for run.sh (#374): "lesson <id> <insert|normal>", "step <n>", "key <xdotool
-- keysym>", "type <text>" (the step's input, then Return). Run from the
-- checkout: lua5.3 spec/tutor/integration/keys.lua [lesson]
package.path = "./?.lua;" .. package.path
local tutor = require("vimado.tutor")

-- modal keynames xdotool names otherwise
local SYMS = {
  ["$"] = "dollar", ["{"] = "braceleft", ["}"] = "braceright", [";"] = "semicolon", [","] = "comma",
  ["'"] = "apostrophe", [">"] = "greater", ["<"] = "less", [":"] = "colon", ["/"] = "slash",
  ["."] = "period", ["*"] = "asterisk", ["#"] = "numbersign", ["\""] = "quotedbl", ["@"] = "at",
  ["\\"] = "backslash", ["|"] = "bar", ["="] = "equal", ["-"] = "minus", ["+"] = "plus",
  ["&"] = "ampersand", ["["] = "bracketleft", ["]"] = "bracketright",
}
-- modal keynames ("Control+w") and globals as bindings writes them ("mod+Shift+j")
local MODS = { Control = "ctrl", Shift = "shift", Mod1 = "alt", Mod4 = "super", mod = "super" }

local function sym(name)
  local parts = {}
  local rest = name
  while true do
    local m, tail = rest:match("^(%w+)%+(.+)$")
    if not m then break end
    parts[#parts + 1] = assert(MODS[m], "no xdotool modifier for " .. m)
    rest = tail
  end
  parts[#parts + 1] = SYMS[rest] or rest
  return table.concat(parts, "+")
end

-- a step that launches (insert, change) picks xterm unless it names its input
local function input(step)
  if step.input then return step.input end
  for _, c in ipairs(step.calls or {}) do
    if c[1] == "insert" or (c[1] == "operate" and c[2] == "change") then return "xterm" end
  end
end

for i, lesson in ipairs(tutor.LESSONS) do
  if not arg[1] or arg[1] == lesson.id or tonumber(arg[1]) == i then
    print(("lesson %s %s"):format(lesson.id, lesson.insert and "insert" or "normal"))
    for n, step in ipairs(lesson.steps) do
      print("step " .. n)
      for _, k in ipairs(step.solution) do print("key " .. sym(k)) end
      local text = input(step)
      if text then print("type " .. text) end
    end
  end
end
