-- vimado/modehint.lua — the labelled keys of a modal keytable, for the keyhint
-- strip and the palette's `modes` section (#162, components/Keyhint, Modal).
-- Labels come from the keytable (vimado/modal.help). An entry without a label
-- is left out: the hint lists what it can name. Pure: no AwesomeWM requires.
local modal = require("vimado.modal")

local M = {}

-- pattern -> what to show on a key chip
local PATTERN_KEY = { ["%d"] = "0-9", ["%a"] = "a-z", ["%w"] = "a-z0-9" }

local function shown(key)
  if key == "Escape" then return "esc" end
  -- an exact-key pattern ("%*", the * motion) shows as its key
  -- "*" is a catch-all (f{c}: the class letter)
  if key == "*" then return "{c}" end
  return PATTERN_KEY[key] or modal.display((key:gsub("^%%(%p)$", "%1")))
end

-- a keytable's labelled entries, in help order: { key=, label=, sub=bool }
local function labelled(kt)
  local out = {}
  for _, h in ipairs(modal.help(kt)) do
    if h.label and h.label ~= "" then out[#out + 1] = h end
  end
  return out
end

-- the strip for modes.info(): { head = { key, label } | nil, items = { { key, label }, ... } }
-- head names the open sub-state ("t" "tag"); a sub-state's key ends in an
-- ellipsis ("t…"); Escape is added unless the table binds it itself.
function M.strip(info)
  if not (info and info.table) then return nil end
  local items, esc = {}, false
  for _, h in ipairs(labelled(info.table)) do
    local key = shown(h.key)
    if key == "esc" then esc = true end
    items[#items + 1] = { key = key .. (h.sub and "…" or ""), label = h.label }
  end
  local pending = info.pending ~= "" and info.pending or nil
  if not esc then items[#items + 1] = { key = "esc", label = pending and "back" or "leave" } end
  local head
  if info.keys and #info.keys > 0 then head = { key = info.pending, label = info.label } end
  return { head = head, items = items }
end

-- the sub-state an entry opens, or nil
local function sub_of(e)
  if type(e) ~= "table" or type(e[1]) == "function" or e.press ~= nil or e.release ~= nil then return nil end
  return e
end

-- every labelled leaf of a keytable, sub-states included, with the keys to
-- press: { { keys = { "t", "." }, label = "wider master" }, ... }.
-- A sub-state may point back up: each table is walked once per path.
function M.leaves(kt)
  local out = {}
  local function walk(t, path, seen)
    for _, h in ipairs(labelled(t)) do
      local keys = { table.unpack(path) }
      keys[#keys + 1] = shown(h.key)
      local sub = h.sub and sub_of(t[h.key])
      if sub then
        if not seen[sub] then
          seen[sub] = true
          walk(sub, keys, seen)
          seen[sub] = nil
        end
      else
        out[#out + 1] = { keys = keys, label = h.label }
      end
    end
  end
  walk(kt, {}, { [kt] = true })
  return out
end

return M
