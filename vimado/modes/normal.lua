-- vimado/modes/normal.lua — normal mode's keytable (#190, ADR 0012): the desktop
-- as a vim document. Tags are lines, clients are words (vimado/document.lua);
-- keys run the commands in `cmd` (vimado/modes/cmd.lua at runtime, fakes in
-- spec/modes_normal_spec.lua). Pure: no AwesomeWM requires.
--
-- Registration: each feature is a fragment module vimado/modes/normal/<feature>.lua
-- exporting keys(cmd, shared) -> keytable fragment, listed in M.PARTS.
-- keytable() strict-merges the parts, so two features binding one key fail
-- loudly (in busted) instead of shadowing each other. `shared` is one table
-- per keytable for state between parts: `find` ({ name, arg }, the last f/F).
--
-- Generators the parts and other modes reuse:
-- - motion_keys(handler, shared): every document motion under its keys, plus
--   the M.ARGS repeats (; ,), calling handler(name, count, arg, ctx). Normal mode
--   moves the cursor; an operator (#191: d{motion}) or visual mode (#160)
--   passes its own handler.
-- - object_keys(handler): the text objects (iw aw ip ap ic) under i / a,
--   calling handler(name, count, ctx).
-- Both return what the handler returns: a change's undo closure (vimado/modal).
-- Counts collect at the root (vimado/modal.lua): 3j, 5G, 3dw; keypad digits
-- aren't counts.
local document = require("vimado.document")

local M = {}

-- the features, in merge order; a new feature adds one line
M.PARTS = {
  "vimado.modes.normal.motions",
  "vimado.modes.normal.window",
  "vimado.modes.normal.jumps",
  "vimado.modes.normal.search",
  "vimado.modes.normal.visual",
  "vimado.modes.normal.marks",
  "vimado.modes.normal.screens",
  "vimado.modes.normal.scroll",
  "vimado.modes.normal.tag",
  "vimado.modes.normal.commands",
  "vimado.modes.normal.operators",
  "vimado.modes.normal.repeat",
  "vimado.modes.normal.insert",
  "vimado.modes.normal.desktop",
  "vimado.modes.normal.session",
  "vimado.modes.normal.lines",
  "vimado.modes.normal.launch",
  "vimado.modes.normal.scratch",
  "vimado.modes.normal.macros",
  "vimado.modes.normal.ai",
  "vimado.modes.normal.float",
  "vimado.modes.normal.pin",
}

-- what the keyhint shows for each motion, and for the sub-states on the way
M.LABELS = {
  j = "line down", k = "line up", G = "last line (n: line n)", gg = "first line (n: line n)",
  ["}"] = "next empty line", ["{"] = "previous empty line",
  h = "previous client", l = "next client", ["0"] = "first client", ["$"] = "last client",
  w = "next client, across lines", b = "previous client, across lines", e = "end of line",
  f = "find by class", F = "find by class, back", ["*"] = "next of this class", ["#"] = "previous of this class",
  [";"] = "repeat find", [","] = "repeat find, reversed",
  n = "next match", N = "previous match",
}
M.PREFIX_LABELS = { g = "go" }

-- the motions that read one more key: f{c}, F{c}
M.TAKES_KEY = { f = true, F = true }

-- keys that repeat a motion with remembered arguments: key -> fn(shared)
-- returning the motion's name and argument, or nil when there is nothing to
-- repeat. n / N repeat the last `/` query (shared.search, #193); they are
-- document motions too (for d{motion}), so motion_keys skips names bound here.
M.ARGS = {
  n = function(shared) if shared.search then return "n", shared.search end end,
  N = function(shared) if shared.search then return "N", shared.search end end,
  [";"] = function(shared) local f = shared.find; if f then return f.name, f.arg end end,
  [","] = function(shared)
    local f = shared.find
    if f then return f.name == "f" and "F" or "f", f.arg end
  end,
}

M.OBJECTS = {
  i = { label = "inner", w = "client", p = "paragraph (lines in one ink)", c = "clients of this class" },
  a = { label = "around", w = "client", p = "paragraph with its ink" },
}

local function is_action(v)
  return type(v) == "function"
    or (type(v) == "table" and (type(v[1]) == "function" or v.press ~= nil or v.release ~= nil))
end

-- strict deep merge of keytable fragments: sub-states merge, `patterns`
-- lists concatenate, equal labels agree. A key bound on both sides (action
-- over action, or an action against a sub-state) raises unless `override`
-- is true; then `from` wins.
function M.merge(into, from, override, path)
  path = path or ""
  for k, v in pairs(from) do
    local have, where = into[k], path .. tostring(k)
    if have == nil then
      into[k] = v
    elseif k == "patterns" then
      for _, p in ipairs(v) do have[#have + 1] = p end
    elseif k == "label" or k == "timeout" or k == "single_shot" or k == "global" or k == "doc" or k == "row" then
      if have ~= v and not override then
        error(("normal: %s set twice (%s, %s)"):format(where, tostring(have), tostring(v)), 2)
      end
      into[k] = v
    elseif type(v) == "table" and type(have) == "table" and not is_action(v) and not is_action(have) then
      M.merge(have, v, override, where)
    elseif override then
      into[k] = v
    else
      error(("normal: key %s bound twice"):format(where), 2)
    end
  end
  return into
end

-- put entry at the key sequence `name` (one key per character) in kt
local function place(kt, name, entry, label)
  local t = kt
  for i = 1, #name - 1 do
    local ch = name:sub(i, i)
    t[ch] = t[ch] or { label = M.PREFIX_LABELS[name:sub(1, i)] }
    t = t[ch]
  end
  local last = name:sub(-1)
  if last == "*" then
    -- "*" is modal's catch-all: bind the key as an exact pattern instead
    t.patterns = t.patterns or {}
    table.insert(t.patterns, { "%*", entry, label = label })
  else
    t[last] = entry
  end
end

-- handler(name, count, arg) -> a fragment with every motion of
-- document.motions under its keys, f / F remembering their letter in
-- shared.find, and the M.ARGS repeats, labelled
function M.motion_keys(handler, shared)
  shared = shared or {}
  local kt = {}
  for name in pairs(document.motions) do
    if M.ARGS[name] then goto skip end
    local label = M.LABELS[name] or name
    local entry
    if M.TAKES_KEY[name] then
      entry = { label = label, ["*"] = { function(ctx)
        shared.find = { name = name, arg = ctx.key }
        return handler(name, ctx.count, ctx.key, ctx)
      end, label = "class initial" } }
    else
      entry = { function(ctx) return handler(name, ctx.count, nil, ctx) end, label = label }
    end
    place(kt, name, entry, label)
    ::skip::
  end
  for key, provider in pairs(M.ARGS) do
    kt[key] = { function(ctx)
      local name, arg = provider(shared)
      if name then return handler(name, ctx.count, arg, ctx) end
    end, label = M.LABELS[key] or key }
  end
  return kt
end

-- handler(name, count) -> { i = { w, p, c }, a = { w, p } }: the text
-- objects of document.object ("iw", "ap", ...), labelled
function M.object_keys(handler)
  local kt = {}
  for prefix, objs in pairs(M.OBJECTS) do
    local sub = { label = objs.label }
    for ch, label in pairs(objs) do
      if ch ~= "label" then
        local name = prefix .. ch
        sub[ch] = { function(ctx) return handler(name, ctx.count, ctx) end, label = label }
      end
    end
    kt[prefix] = sub
  end
  return kt
end

-- the parts' key-path globals (a part's optional globals()): the globals
-- vimado/bindings.lua can't derive from a key, { { id, global, keys, group } }
function M.globals()
  local out = {}
  for _, part in ipairs(M.PARTS) do
    local p = require(part)
    if p.globals then
      for _, g in ipairs(p.globals()) do out[#out + 1] = g end
    end
  end
  return out
end

-- cmd -> the keytable vimado.modes registers as "normal"
-- `shared` may be passed in: visual mode reads the same find / search / change
function M.keytable(cmd, shared)
  local kt
  shared, kt = shared or {}, { label = "normal" }
  for _, part in ipairs(M.PARTS) do M.merge(kt, require(part).keys(cmd, shared)) end
  return kt
end

return M
