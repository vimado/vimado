-- vimado/marks.lua — vim's letter marks over clients (#164, ADR 0012): m{a-z}
-- marks the focused client, '{a} / `{a} jump to it. A letter names one client
-- (setting it again moves it); a client can carry several letters. Marks are
-- per session and die with their client. Client ids are opaque (vimado.compat.client_id).
-- No uppercase marks: client marks are already global across screens.
-- Pure: no AwesomeWM requires; one table per session (vimado/modes/cmd.lua).
local M = {}
M.__index = M

function M.new() return setmetatable({ by_letter = {} }, M) end

-- a mark letter is one lowercase ASCII letter
function M.valid(letter) return type(letter) == "string" and letter:match("^%l$") ~= nil end

-- mark client `id` with `letter`; returns the client that lost it (or nil)
function M:set(letter, id)
  assert(M.valid(letter), "marks: bad letter " .. tostring(letter))
  local old = self.by_letter[letter]
  self.by_letter[letter] = id
  if old ~= id then return old end
end

-- the client a letter marks, or nil
function M:get(letter) return self.by_letter[letter] end

-- the letters on client `id`, sorted, as one string ("" when unmarked)
function M:letters(id)
  local out = {}
  for letter, v in pairs(self.by_letter) do
    if v == id then out[#out + 1] = letter end
  end
  table.sort(out)
  return table.concat(out)
end

-- the list shown while `'` waits for a letter (#330): one row per mark, sorted
-- by letter, { letter =, line =, label = }. find(id) -> line number, label of
-- the client the mark names, or nil when it is not on a line (gone); such
-- marks are left out.
function M:rows(find)
  local out = {}
  for letter, id in pairs(self.by_letter) do
    local line, label = find(id)
    if line then out[#out + 1] = { letter = letter, line = line, label = label or "" } end
  end
  table.sort(out, function(a, b) return a.letter < b.letter end)
  return out
end

-- every letter mark as { [letter] = id }, for vimado/docstate (#806): a copy,
-- so a caller can never write into the session's marks through it
function M:map()
  local out = {}
  for letter, id in pairs(self.by_letter) do out[letter] = id end
  return out
end

-- the client is gone: drop its letters -> true when it had any
function M:forget(id)
  local had = false
  for letter, v in pairs(self.by_letter) do
    if v == id then self.by_letter[letter] = nil; had = true end
  end
  return had
end

return M
