-- vimado/registers.lua — vim's registers over clients (#191, ADR 0012). An entry
-- is { op = "cut" | "yank", ids = { client id, ... }, linewise = bool }.
-- Cut clients are hidden, never killed: they wait in a register until a put
-- shows them again. Pure: no AwesomeWM requires; vimado/modes/operate.lua
-- holds one store per session and hides / shows the clients.
--
-- Registers: "" (unnamed) holds the last cut or yank; "a .. "z store one
-- (and "" too, as in vim); "A .. "Z append to "a .. "z. No numbered
-- registers: a cut client nothing holds any more is an orphan, and store()
-- returns those ids so the caller shows them where they are. Nothing is lost.
local M = {}
M.__index = M

function M.new() return setmetatable({ regs = {} }, M) end

-- every cut id some register holds
local function held(regs)
  local out = {}
  for _, e in pairs(regs) do
    if e.op == "cut" then for _, id in ipairs(e.ids) do out[id] = true end end
  end
  return out
end

-- entry into register `name` (nil or '"': the unnamed one) -> the orphan ids, sorted
function M:store(entry, name)
  local before = held(self.regs)
  local e = { op = entry.op, ids = { table.unpack(entry.ids) }, linewise = entry.linewise and true or false }
  if name and name:match("^%u$") then
    name = name:lower()
    local old = self.regs[name]
    if old then
      -- appending: one entry, a cut if either part was
      local ids = { table.unpack(old.ids) }
      for _, id in ipairs(e.ids) do ids[#ids + 1] = id end
      e = { op = (old.op == "cut" or e.op == "cut") and "cut" or "yank", ids = ids,
            linewise = old.linewise or e.linewise }
    end
  end
  if name and name ~= '"' then self.regs[name] = e end
  self.regs['"'] = e
  local after, orphans = held(self.regs), {}
  for id in pairs(before) do if not after[id] then orphans[#orphans + 1] = id end end
  table.sort(orphans)
  return orphans
end

-- the entry in register `name` (default ""), or nil
function M:get(name)
  return self.regs[name and name:lower() or '"']
end

-- a client closed: drop it from every entry
function M:forget(id)
  for _, e in pairs(self.regs) do
    for i = #e.ids, 1, -1 do
      if e.ids[i] == id then table.remove(e.ids, i) end
    end
  end
end

return M
