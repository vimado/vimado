-- vimado/registers.lua — vim's registers over clients (#191, ADR 0012). An entry
-- is { ids = { client id, ... }, cut = { [id] = true }, linewise = bool,
-- lines = { { ids, name?, pinned?, ink? }, ... }? } (`lines`: a linewise entry's line
-- structure, so a put makes those lines again, ADR 0015):
-- `cut` marks the ids a cut took (hidden until a put), the others were
-- copied; an appended register mixes both. Pure: no AwesomeWM requires;
-- vimado/modes/operate.lua holds one store per session and hides / shows the
-- clients.
--
-- Registers, as in vim: "" (unnamed) holds the last cut or yank; "a .. "z
-- store one (and "" too); "A .. "Z append to "a .. "z. An unnamed cut
-- shifts "1 .. "9 and becomes "1 (so x.. keeps three clients cut, #194); an
-- unnamed yank goes to "0. A cut client nothing holds any more (pushed off
-- "9, overwritten) is an orphan: the caller shows it where it is (holds(),
-- store()'s result). Nothing is lost.
--
-- Text (#251): the palette's query in normal mode yanks into "0 and cuts
-- into "- (vim's small delete register), both also "", as entries with a
-- `text` and no ids; C-r and p put that text. They leave "1 .. "9 alone, so
-- a text cut never orphans a client.
local luacompat = require("vimado.luacompat")
local M = {}
M.__index = M

function M.new() return setmetatable({ regs = {} }, M) end

-- every cut id some register holds
local function held(regs)
  local out = {}
  for _, e in pairs(regs) do
    for _, id in ipairs(e.ids) do if e.cut[id] then out[id] = true end end
  end
  return out
end

-- { op = "cut" | "yank", ids, linewise, lines? } into register `name` (nil or '"':
-- the unnamed one) -> the orphan ids, sorted. A text entry is { op, text }.
function M:store(entry, name)
  local before = held(self.regs)
  local e = { ids = {}, cut = {}, linewise = entry.linewise and true or false, text = entry.text }
  local groups = {}
  local function add(id, cut)
    e.ids[#e.ids + 1] = id
    if cut then e.cut[id] = true end
  end
  if name and name:match("^%u$") then
    name = name:lower()
    local old = self.regs[name]
    if old then
      for _, id in ipairs(old.ids) do add(id, old.cut[id]) end
      e.linewise = old.linewise or e.linewise
      for _, g in ipairs(old.lines or {}) do groups[#groups + 1] = g end
    end
  end
  for _, id in ipairs(entry.ids or {}) do add(id, entry.op == "cut") end
  for _, g in ipairs(entry.lines or {}) do
    groups[#groups + 1] = { ids = { luacompat.unpack(g.ids) }, name = g.name, pinned = g.pinned, ink = g.ink }
  end
  if e.linewise and #groups > 0 then e.lines = groups end
  if name and name ~= '"' then
    self.regs[name] = e
  elseif entry.op == "cut" then
    for i = 9, 2, -1 do self.regs[tostring(i)] = self.regs[tostring(i - 1)] end
    self.regs["1"] = e
  else
    self.regs["0"] = e
  end
  self.regs['"'] = e
  local after, orphans = held(self.regs), {}
  for id in pairs(before) do if not after[id] then orphans[#orphans + 1] = id end end
  table.sort(orphans)
  return orphans
end

-- whether some register holds `id` as a cut
function M:holds(id)
  return held(self.regs)[id] == true
end

-- the entry in register `name` (default ""), or nil
function M:get(name)
  return self.regs[name and name:lower() or '"']
end

-- the register names in vim's :registers order (#596)
M.NAMES = { '"', "-" }
for i = 0, 9 do M.NAMES[#M.NAMES + 1] = tostring(i) end
for b = ("a"):byte(), ("z"):byte() do M.NAMES[#M.NAMES + 1] = string.char(b) end

-- the registers that hold clients, in M.NAMES order -> { { name, entry }, ... };
-- a text entry (#251) and one whose clients all closed are left out
function M:list()
  local out = {}
  for _, name in ipairs(M.NAMES) do
    local e = self.regs[name]
    if e and #e.ids > 0 then out[#out + 1] = { name = name, entry = e } end
  end
  return out
end

-- a client closed: drop it from every entry
function M:forget(id)
  for _, e in pairs(self.regs) do
    for i = #e.ids, 1, -1 do
      if e.ids[i] == id then table.remove(e.ids, i) end
    end
    for _, g in ipairs(e.lines or {}) do
      for i = #g.ids, 1, -1 do
        if g.ids[i] == id then table.remove(g.ids, i) end
      end
    end
    e.cut[id] = nil
  end
end

return M
