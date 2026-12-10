-- vimado/modes/normal/ai.lua — vimado AI's chat key (#213), the last global that was
-- bound outside the single key source (ADR 0014, 0016). Without `ai` the part
-- is empty. With it: `ga` toggles the chat prompt (the g prefix is vim's "go"),
-- and `ai.keybinding` (default mod+g) is its global, a key path like mod+n's.
-- mod+g can't be derived: it already derives for the g prefix, so with the
-- default keybinding the prefix gives its global up (`global = false`); reach
-- the g keys through the modal entry key (mod+; g). Pure.
local M = {}

local DESCRIPTION, GROUP = "Toggle vimado AI chat", "vimado ai"

local function cfg() return require("vimado.config") end

-- ai.keybinding is { modifier, key }: the combo string a global takes
local function combo(kb) return kb[1] .. "+" .. kb[2] end

function M.keys(cmd)
  local c = cfg()
  if not c.ai then return {} end
  local g = { a = { function() cmd.ai_toggle() end, exit = true, label = "vimado AI chat",
                    description = DESCRIPTION, group = GROUP,
                    -- docs/KEYBINDINGS.md's row (bin/gen-keys.lua, #272)
                    doc = "toggle vimado AI chat (with `ai` on; [ai.md](ai.md))" } }
  local kb = c.ai.keybinding
  -- the g prefix's own mod+g, when vimado AI takes that combo
  if kb[2] == "g" and kb[1] == c.modkey then g.global = false end
  return { g = g }
end

-- the key-path globals: { id, global, keys, group }
function M.globals()
  local c = cfg()
  if not c.ai then return {} end
  return { { id = DESCRIPTION, global = combo(c.ai.keybinding), keys = { "g", "a" }, group = GROUP,
             doc = "vimado AI chat (when `ai` is on; `ai.keybinding`, [ai.md](ai.md#configuration))" } }
end

return M
