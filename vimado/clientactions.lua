-- vimado/clientactions.lua — a client's action list (#323): middle-click on a
-- manga tasklist task or a gutter minimap cell. Rows for the command
-- palette's pick list; vimado/clientmenu.lua opens it and runs the pick
-- through vimado/modes/cmd.lua. Pure: no awful/wibox/gears/beautiful.
local lines = require("vimado.lines")
local skin = require("vimado.skin")
local tasklist = require("vimado.tasklist")

local M = {}

-- the knob's ids (config.client_actions), in the stock order: close last,
-- as the list opens on its first row and a stray Enter must not close
M.IDS = { "floating", "sticky", "ontop", "maximized", "line", "freeze", "mark", "client_mode", "close" }

M.TITLE_CHARS = 24  -- the title's window name, cut (vimado/tasklist.shorten)

-- glyphs: the client property glyphs (manga's text set: a palette row is
-- text in both skins); labels: the property name, or a verb
local PROP = skin.prop_glyphs.manga
local SPEC = {
  close       = { glyph = "\u{00D7}", icon = "close", label = "act_close", danger = true },
  floating    = { glyph = PROP.floating, icon = "floating", label = "prop_floating", prop = "floating" },
  sticky      = { glyph = PROP.sticky, icon = "sticky", label = "prop_sticky", prop = "sticky" },
  ontop       = { glyph = PROP.ontop, icon = "ontop", label = "prop_ontop", prop = "ontop" },
  maximized   = { glyph = PROP.maximized, icon = "maximized", label = "prop_maximized", prop = "maximized" },
  line        = { glyph = "#", icon = "line", label = "act_line" },
  freeze      = { glyph = PROP.frozen, icon = "frozen" },
  mark        = { glyph = PROP.marked, icon = "marked", label = "act_mark", prop = "marked" },
  client_mode = { glyph = "\u{203A}", icon = "mode", label = "act_client_mode" },
}

-- nil if `ids` is a valid knob value (false, or a list of known ids, each
-- once), else the error
function M.check(ids)
  if ids == false then return nil end
  local want = "'client_actions' must be false or a list of action ids (one of: "
    .. table.concat(M.IDS, ", ") .. ")"
  if type(ids) ~= "table" then return want end
  local n = 0
  for _ in pairs(ids) do n = n + 1 end
  if n == 0 or n ~= #ids then return want end
  local seen = {}
  for i, id in ipairs(ids) do
    if type(id) ~= "string" or not SPEC[id] then
      return ("'client_actions[%d]': unknown action %q (one of: %s)"):format(i, tostring(id),
        table.concat(M.IDS, ", "))
    end
    if seen[id] then return ("'client_actions[%d]': %q is listed twice"):format(i, id) end
    seen[id] = true
  end
end

-- rows(c, ids, opts) -> pick-list rows { glyph, label, hint?, danger?, id },
-- in the order of ids. c: a client or a table with its fields (floating,
-- sticky, ontop, maximized, marked, vimado_frozen, first_tag?). A toggle's
-- hint is its state now; freeze reads "thaw" on a frozen client.
-- opts.modal: client mode exists (config.modal); without it the row drops.
-- opts.line: c's line index, for the move row's hint.
function M.rows(c, ids, opts)
  opts = opts or {}
  local out = {}
  for _, id in ipairs(ids or {}) do
    local s = SPEC[id]
    if id ~= "client_mode" or opts.modal then
      local row = { id = id, glyph = s.glyph, icon = s.icon, label = s.label and skin.text(skin.active, s.label), danger = s.danger }
      if s.prop then row.hint = skin.t(c[s.prop] and "act_on" or "act_off") end
      if id == "freeze" then row.label = skin.t(c.vimado_frozen and "act_thaw" or "act_freeze") end
      if id == "line" and opts.line then row.hint = skin.t("act_now"):format(opts.line) end
      out[#out + 1] = row
    end
  end
  return out
end

-- line_rows(names, current) -> the move list: every line but `current` (c's
-- line), then a new last line. names: the screen's line titles in order
-- (vimado/liner title). A row's `line` is the n for cmd.move_to_tag (past the
-- end: a new line).
function M.line_rows(names, current)
  local out = {}
  for i, name in ipairs(names) do
    if i ~= current then out[#out + 1] = { glyph = tostring(i), label = lines.label(i, name), line = i } end
  end
  out[#out + 1] = { glyph = "+", icon = "plus", label = skin.t("act_new_line"), line = #names + 1 }
  return out
end

-- the list's title: the class, lower case, and the window name cut to
-- TITLE_CHARS (one app's windows look alike by class alone)
function M.title(c)
  local class = c.class and c.class ~= "" and c.class:lower() or "client"
  local name = tasklist.shorten(c.name, M.TITLE_CHARS)
  return name == "" and class or class .. " · " .. name
end

-- folded_rows(clients) -> a pick list of a `+n` task or cell's folded
-- clients ({ class, name }): pick one, then its actions. `client` is the
-- index into clients.
function M.folded_rows(clients)
  local out = {}
  for i, c in ipairs(clients) do
    out[#out + 1] = { glyph = "\u{25A2}", icon = "client", label = c.class and c.class ~= "" and c.class:lower() or "client",
      hint = c.name, client = i }
  end
  return out
end

return M
