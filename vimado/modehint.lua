-- vimado/modehint.lua — the labelled keys of a modal keytable, for the keyhint
-- strip and panel and the palette's `modes` section (#162, #220,
-- components/Keyhint, Modal).
-- Labels come from the keytable (vimado/modal.help). An entry without a label
-- is left out: the hint lists what it can name. Pure: no AwesomeWM requires.
local luacompat = require("vimado.luacompat")
local modal = require("vimado.modal")
local linenormal = require("vimado.linenormal")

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

-- a help key -> the keyname that presses it, or nil for a pattern or "*"
-- (a pattern wants a key of the user's: f{c}, m{a}). "%*" is the * motion.
local function pressed(key)
  if key == "*" then return nil end
  local p = key:match("^%%(%p)$")
  if p then return p end
  if key:sub(1, 1) == "%" then return nil end
  return key
end

-- the strip for modes.info(): { head = { key, label } | nil, items = { { key, label, press }, ... } }
-- press: the keyname a tap on the item feeds (#465; vimado/modes.lua press), nil
-- for a pattern (0-9, {c}): a tap can't say which key.
-- head names the open sub-state ("t" "tag"); a sub-state's key ends in an
-- ellipsis ("t…"); Escape is added unless the table binds it itself, then
-- "? help": vimado/modes.lua reserves ? in every mode (the mode's palette, #329).
-- The query's normal mode (cmdline) runs on the palette's grabber: no ? there.
function M.strip(info)
  if not (info and info.table) then return nil end
  local items, esc, help = {}, false, false
  for _, h in ipairs(labelled(info.table)) do
    local key = shown(h.key)
    if key == "esc" then esc = true end
    if h.key == "?" or h.key == "question" then help = true end
    items[#items + 1] = { key = key .. (h.sub and "…" or ""), label = h.label, press = pressed(h.key) }
  end
  local pending = info.pending ~= "" and info.pending or nil
  if not esc then items[#items + 1] = { key = "esc", label = pending and "back" or "leave", press = "Escape" } end
  if not help and info.mode ~= linenormal.MODE then items[#items + 1] = { key = "?", label = "help", press = "?" } end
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
-- press: { { keys = { "t", "." }, label = "wider master", path = { "t", "." },
-- doc =, row =, entry = }, ... }. keys are shown as the hint shows them; path is
-- the keynames to feed (vimado/modes.lua feed), nil when a pattern is on the way:
-- then prefix is the keynames before it ({} at the root), which leave the mode waiting for it;
-- doc / row / entry are the entry's (entry nil for a pattern), for
-- bin/gen-keys.lua (#272). opts.rows: a sub-state with a doc or row is one leaf
-- (sub = true), not walked: its docs row covers its keys.
-- A sub-state may point back up: each table is walked once per path.
function M.leaves(kt, opts)
  local rows = opts and opts.rows
  local out = {}
  -- raw: the keynames so far; open: a pattern was met, so raw stops there
  local function walk(t, path, seen, raw, open)
    for _, h in ipairs(labelled(t)) do
      local keys = { luacompat.unpack(path) }
      keys[#keys + 1] = shown(h.key)
      local name = not open and pressed(h.key)
      local rawp = raw
      if name then
        rawp = { luacompat.unpack(raw) }
        rawp[#rawp + 1] = name
      end
      local sub = h.sub and sub_of(t[h.key])
      if sub and not (rows and (h.doc or h.row)) then
        if not seen[sub] then
          seen[sub] = true
          walk(sub, keys, seen, rawp, not name)
          seen[sub] = nil
        end
      else
        out[#out + 1] = { keys = keys, label = h.label, path = name and rawp or nil, prefix = not name and rawp or nil,
                          doc = h.doc, row = h.row,
                          entry = t[h.key], sub = h.sub or nil }
      end
    end
  end
  walk(kt, {}, { [kt] = true }, {}, false)
  return out
end

-- ── the keyhint knob's triggers and the full-mode panel (#220) ──────────

-- does keyhint config kh (settings-normalized) draw the panel, not the strip?
function M.panel(kh)
  return type(kh) == "table" and (kh.show == "timeout" or kh.show == "key")
end

-- the panel's visibility: kh (config.keyhint), shown (now), event: "enter" /
-- "state" (a mode entered, or its keys or sub-state changed), "exit",
-- "timeout" (an armed wait ran out), "key" (the hint key, any mode)
-- -> shown, arm (seconds to wait before a "timeout" event) or nil.
-- timeout (which-key): every enter / state hides it and re-arms; key: the
-- key toggles it and it follows the sub-states until the mode exits.
function M.trigger(kh, shown, event)
  if event == "exit" then return false end
  if kh.show == "timeout" then
    if event == "timeout" then return true end
    if event == "enter" or event == "state" then return false, kh.timeout / 1000 end
    return shown
  end
  if event == "key" then return not shown end
  if event == "enter" or event == "timeout" then return false end
  return shown
end

-- ── the palette trigger (#511) ──────────────────────────────────────────

-- the palette's wait (seconds) after event ("enter", "state", "keys": a mode
-- entered, its sub-state changed, a key was typed), or nil for none: kh.show
-- isn't "palette", the mode is the query's own normal mode (it runs on the
-- palette's grabber), or the table has no key to feed. A later event
-- re-arms: the palette opens only after `timeout` ms without a key.
function M.palette_wait(kh, event, info)
  if type(kh) ~= "table" or kh.show ~= "palette" then return nil end
  if event ~= "enter" and event ~= "state" and event ~= "keys" then return nil end
  if not (info and info.table) or info.mode == linenormal.MODE then return nil end
  for _, leaf in ipairs(M.leaves(info.table)) do
    if leaf.path then return kh.timeout / 1000 end
  end
  return nil
end

-- n keys over at most `cols` columns (0: one column) -> rows per column
function M.rows_for(n, cols)
  if n <= 0 then return 1 end
  if cols < 1 then return n end
  return math.ceil(n / cols)
end

-- items -> columns of `rows` items, filled top to bottom
function M.columns(items, rows)
  local cols = {}
  for i, it in ipairs(items) do
    local c = math.floor((i - 1) / rows) + 1
    cols[c] = cols[c] or {}
    table.insert(cols[c], it)
  end
  return cols
end

-- greedy line breaking for the strip (#329): widths[i] the px width of item
-- i, sep the separator's, room the widest a row may be -> { { first, last }, ... }.
-- An item wider than room gets a row of its own.
function M.wrap(widths, sep, room)
  local rows, first, w = {}, nil, 0
  for i, iw in ipairs(widths) do
    if first and w + sep + iw > room then
      rows[#rows + 1] = { first, i - 1 }
      first = nil
    end
    if first then w = w + sep + iw else first, w = i, iw end
  end
  if first then rows[#rows + 1] = { first, #widths } end
  return rows
end

-- the strip item under a tap (#465): widths / sep as for wrap, rows its
-- result, line_h a text line's height, box_w the textbox's width (each line
-- centred in it), x / y the tap in the textbox -> item index, or nil (a
-- separator, the margins, past the last line)
function M.hit(widths, sep, rows, line_h, box_w, x, y)
  if y < 0 or line_h <= 0 then return nil end
  local r = rows[math.floor(y / line_h) + 1]
  if not r then return nil end
  local lw = sep * (r[2] - r[1])
  for i = r[1], r[2] do lw = lw + widths[i] end
  local at = (box_w - lw) / 2
  for i = r[1], r[2] do
    if x < at then return nil end
    if x < at + widths[i] then return i end
    at = at + widths[i] + sep
  end
  return nil
end

-- the strip's and the panel's side margin, a 96-dpi px literal sized by px
-- (palette.px). Their widths add the margin twice as drawn: px(28) rounds on
-- its own and comes out 1 px short of 2 * px(14) wherever 14 rounds up.
M.MARGIN = 14
function M.margin(px) return px(M.MARGIN) end
-- a strip or panel holding text_w px of text
function M.outer_width(text_w, px) return text_w + 2 * px(M.MARGIN) end
-- the text a strip or panel of outer_w px holds
function M.inner_width(outer_w, px) return outer_w - 2 * px(M.MARGIN) end
-- the widest a row's text may be in a work area wa_w px wide, gap px clear of each edge
function M.room(wa_w, gap, px) return M.inner_width(wa_w - 2 * gap, px) end

-- the line of a panel column (n lines of equal height in `height` px) under y,
-- or nil
function M.line_at(y, height, n)
  if n < 1 or height <= 0 or y < 0 or y >= height then return nil end
  return math.floor(y * n / height) + 1
end

return M
