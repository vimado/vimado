-- vimado/visual.lua — visual mode's selection over vimado/document (#160, ADR
-- 0012): `v` selects the words from an anchor to the cursor on the document
-- (a range across lines in document order), `V` whole lines, and `space`
-- toggles single clients in or out of it. selection() is what an operator
-- takes: the shape cmd.operate's `{ ids, lines, linewise }` target has.
-- Pure: no AwesomeWM requires; vimado/visualmode.lua keeps one state per session.
local document = require("vimado.document")

local M = {}

-- kind "v" | "V"; anchor { line, word } is where the selection started
function M.new(kind, anchor)
  return { kind = kind, anchor = { line = anchor.line, word = anchor.word }, extra = {} }
end

-- `v` in V switches to characterwise and back; the same key again leaves (-> nil)
function M.switch(st, kind)
  if st.kind == kind then return nil end
  st.kind = kind
  return st
end

-- space: flip one client in or out of the selection
function M.toggle(st, id)
  if id ~= nil then st.extra[id] = not st.extra[id] or nil end
end

local function lines_with(doc, id)
  local out = {}
  for i, l in ipairs(doc.lines) do
    for _, w in ipairs(l.words) do
      if w.id == id then out[#out + 1] = i; break end
    end
  end
  return out
end

local function insert_sorted(list, v)
  for _, x in ipairs(list) do if x == v then return end end
  list[#list + 1] = v
  table.sort(list)
end

-- the selection from the anchor to cursor `cur` -> { ids, lines, linewise }:
-- ids in document order, lines the tag indexes it spans. A toggled client
-- flips: out when the range holds it, in (last) when it doesn't.
function M.selection(st, doc, cur)
  local r = document.range(doc, st.anchor, cur, st.kind == "V" and "linewise" or "inclusive")
  local ids, lines, have = {}, {}, {}
  for _, id in ipairs(r.words) do ids[#ids + 1] = id; have[id] = true end
  for _, i in ipairs(r.lines) do lines[#lines + 1] = i end
  for id in pairs(st.extra) do
    if have[id] then
      for i, x in ipairs(ids) do if x == id then table.remove(ids, i); break end end
    else
      ids[#ids + 1] = id
      for _, i in ipairs(lines_with(doc, id)) do insert_sorted(lines, i) end
    end
  end
  return { ids = ids, lines = lines, linewise = st.kind == "V" }
end

-- iw / aw / ip / ap / ic as a selection: -> anchor, cursor, kind, drop, or nil
-- when there is no such object. Lines (ip, ap) select as V. `drop` lists the
-- ids the anchor..cursor range holds that the object doesn't (ic skips the
-- clients of other classes in between): the caller toggles them out.
function M.object(doc, cur, name, count)
  local r = document.object(doc, cur, name, count)
  if not r or (#r.words == 0 and #r.lines == 0) then return nil end
  local linewise = name:sub(2) == "p"
  local first, last = r.lines[1], r.lines[#r.lines]
  local function word_on(line, id)
    for _, w in ipairs(doc.lines[line].words) do if w.id == id then return id end end
  end
  if linewise or #r.words == 0 then
    return { line = first }, { line = last }, "V"
  end
  local a_id, b_id = r.words[1], r.words[#r.words]
  -- the first / last word's own line among the object's lines
  local a_line, b_line = first, last
  for _, i in ipairs(r.lines) do if word_on(i, a_id) then a_line = i; break end end
  for k = #r.lines, 1, -1 do if word_on(r.lines[k], b_id) then b_line = r.lines[k]; break end end
  local a, c = { line = a_line, word = a_id }, { line = b_line, word = b_id }
  local want, drop = {}, {}
  for _, id in ipairs(r.words) do want[id] = true end
  for _, id in ipairs(document.range(doc, a, c, "inclusive").words) do
    if not want[id] then drop[#drop + 1] = id end
  end
  return a, c, "v", drop
end

return M
