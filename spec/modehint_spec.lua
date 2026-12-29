local modehint = require("vimado.modehint")

local function fn() end

local kt = {
  label = "normal",
  h = { fn, label = "focus left" },
  x = fn, -- no label: left out
  g = { label = "go", g = { fn, label = "first client" }, patterns = { { "%d", fn, label = "view tag n" } } },
  t = { label = "tag", ["."] = { fn, label = "wider master" }, l = { fn, label = "next layout" } },
}

local function pairs_of(items)
  local out = {}
  for i, it in ipairs(items) do out[i] = it.key .. "=" .. it.label end
  return out
end

describe("modehint.strip", function()
  it("is absent without a keytable", function()
    assert.is_nil(modehint.strip(nil))
    assert.is_nil(modehint.strip({ mode = "normal" }))
  end)
  it("lists the labelled keys, a sub-state's with an ellipsis, then esc", function()
    local s = modehint.strip({ table = kt, pending = "", keys = {}, label = "normal" })
    assert.are.same({ "g…=go", "h=focus left", "t…=tag", "esc=leave", "?=help" }, pairs_of(s.items))
    assert.is_nil(s.head)
  end)
  it("shows the open sub-state's keys under a head, esc going back", function()
    local s = modehint.strip({ table = kt.t, pending = "t", keys = { "t" }, label = "tag" })
    assert.are.same({ "t", "tag" }, { s.head.key, s.head.label })
    assert.are.same({ ".=wider master", "l=next layout", "esc=back", "?=help" }, pairs_of(s.items))
  end)
  it("shows a count in the head and a pattern as a range", function()
    local s = modehint.strip({ table = kt.g, pending = "3g", keys = { "g" }, label = "go" })
    assert.are.equal("3g", s.head.key)
    assert.are.same({ "g=first client", "0-9=view tag n", "esc=back", "?=help" }, pairs_of(s.items))
  end)
  it("shows letters as a-z, chords vim-style, a catch-all as {c} and an exact pattern as its key", function()
    local t = { label = "m", ["Control+w"] = { fn, label = "w" }, ["*"] = { fn, label = "any" },
      patterns = { { "%a", fn, label = "mark" }, { "%*", fn, label = "star" } } }
    local s = modehint.strip({ table = t, pending = "", keys = {}, label = "m" })
    assert.are.same({ "{c}=any", "^W=w", "a-z=mark", "*=star", "esc=leave", "?=help" }, pairs_of(s.items))
  end)
  it("keeps a table's own Escape instead of adding one", function()
    local t = { label = "m", Escape = { fn, label = "close" }, a = { fn, label = "a" } }
    assert.are.same({ "esc=close", "a=a", "?=help" }, pairs_of(modehint.strip({ table = t, pending = "", keys = {} }).items))
  end)
  it("reads a press/release pair's label", function()
    local t = { label = "m", a = { press = { fn, label = "down" }, release = fn } }
    assert.are.same({ "a=down", "esc=leave", "?=help" }, pairs_of(modehint.strip({ table = t, pending = "", keys = {} }).items))
  end)
end)

describe("modehint.strip ? help (#329)", function()
  it("leaves ? out of the query's normal mode and when the table binds it", function()
    local t = { label = "m", a = { fn, label = "a" } }
    assert.are.same({ "a=a", "esc=leave" },
      pairs_of(modehint.strip({ mode = "cmdline", table = t, pending = "", keys = {} }).items))
    t["?"] = { fn, label = "search back" }
    assert.are.same({ "?=search back", "a=a", "esc=leave" },
      pairs_of(modehint.strip({ mode = "normal", table = t, pending = "", keys = {} }).items))
  end)
end)

-- every labelled key of every mode, and of each sub-state, reaches the strip:
-- the labelled help entries in help order, then esc (unless bound), then ?
describe("modehint.strip lists every key of every mode (#329)", function()
  local modal = require("vimado.modal")
  local nop = setmetatable({}, { __index = function() return fn end })
  local function check(name, kt, mode)
    local seen = {}
    local function walk(t, pending)
      if seen[t] then return end
      seen[t] = true
      local want, esc = {}, false
      for _, h in ipairs(modal.help(t)) do
        if h.label and h.label ~= "" then
          want[#want + 1] = h.label
          if h.key == "Escape" then esc = true end
        end
      end
      if not esc then want[#want + 1] = pending == "" and "leave" or "back" end
      if mode ~= "cmdline" then want[#want + 1] = "help" end
      local s = modehint.strip({ mode = mode, table = t, pending = pending, keys = pending == "" and {} or { pending },
                                 label = t.label })
      local got = {}
      for i, it in ipairs(s.items) do got[i] = it.label end
      assert.are.same(want, got, name .. " " .. pending)
      for _, h in ipairs(modal.help(t)) do
        local sub = t[h.key]
        if h.sub and type(sub) == "table" and type(sub[1]) ~= "function" and sub.press == nil then
          walk(sub, pending .. h.key)
        end
      end
    end
    walk(kt, "")
    return seen
  end

  it("normal and its sub-states", function()
    local n = 0
    for _ in pairs(check("normal", require("vimado.modes.normal").keytable(nop), "normal")) do n = n + 1 end
    assert.is_true(n > 5)
  end)
  it("visual", function() check("visual", require("vimado.visualmode").keytable(nop, {}), "visual") end)
  it("client", function() check("client", require("vimado.clientmode").keytable(nop), "client") end)
  it("media", function() check("media", require("vimado.mediamode").keytable(nop), "media") end)
  it("pointer", function() check("pointer", require("vimado.pointer").keytable(), "pointer") end)
  it("the query's normal mode, without ?", function()
    local ed = require("vimado.linenormal").new({ get = function() return "" end, set = fn, insert = fn,
      accept = fn, cancel = fn, yank = fn, put = function() return "" end })
    check("cmdline", ed.keytable, "cmdline")
  end)
end)

describe("modehint.wrap (#329)", function()
  it("keeps what fits on one row", function()
    assert.are.same({ { 1, 3 } }, modehint.wrap({ 10, 10, 10 }, 5, 40))
  end)
  it("breaks before the item that overflows", function()
    assert.are.same({ { 1, 2 }, { 3, 4 }, { 5, 5 } }, modehint.wrap({ 10, 10, 10, 10, 10 }, 5, 25))
  end)
  it("gives an item wider than the room a row of its own", function()
    assert.are.same({ { 1, 1 }, { 2, 2 }, { 3, 3 } }, modehint.wrap({ 10, 50, 10 }, 5, 20))
  end)
  it("has no rows for no items", function()
    assert.are.same({}, modehint.wrap({}, 5, 20))
  end)
end)

describe("modehint.leaves", function()
  it("flattens sub-states to the keys to press", function()
    local got = {}
    for _, l in ipairs(modehint.leaves(kt)) do got[#got + 1] = table.concat(l.keys, " ") .. "=" .. l.label end
    assert.are.same({ "g g=first client", "g 0-9=view tag n", "h=focus left", "t .=wider master", "t l=next layout" }, got)
  end)
  it("gives the keys before a pattern as prefix, the path otherwise (#507)", function()
    local by = {}
    for _, l in ipairs(modehint.leaves(kt)) do by[table.concat(l.keys, " ")] = l end
    assert.are.same({ "g" }, by["g 0-9"].prefix)
    assert.is_nil(by["g 0-9"].path)
    assert.are.same({ "g", "g" }, by["g g"].path)
    assert.is_nil(by["g g"].prefix)
  end)
  it("survives a sub-state pointing back up", function()
    local root = { label = "r", a = { fn, label = "a" } }
    root.s = { label = "s", back = root, b = { fn, label = "b" } }
    local n = #modehint.leaves(root)
    assert.are.equal(2, n)
  end)
  it("lists the real normal keytable", function()
    local cmd = setmetatable({}, { __index = function() return fn end })
    local t = require("vimado.modes.normal").keytable(cmd)
    local leaves = modehint.leaves(t)
    assert.is_true(#leaves > 15)
    for _, l in ipairs(leaves) do assert.is_truthy(l.label) end
  end)
end)

-- the keyhint knob's triggers and the full-mode panel (#220)
describe("modehint.trigger", function()
  local T = { show = "timeout", timeout = 600, key = "F1" }
  local K = { show = "key", timeout = 600, key = "F1" }

  it("timeout: hides and arms on entering a mode or a sub-state, shows when it fires", function()
    assert.are.same({ false, 0.6 }, { modehint.trigger(T, false, "enter") })
    assert.are.same({ true }, { modehint.trigger(T, false, "timeout") })
    -- a key that opens a sub-state re-arms: the panel follows what is typed
    assert.are.same({ false, 0.6 }, { modehint.trigger(T, true, "state") })
    assert.are.same({ false }, { modehint.trigger(T, true, "exit") })
    -- the hint key does nothing here
    assert.are.same({ true }, { modehint.trigger(T, true, "key") })
  end)

  it("key: the key toggles it, a new sub-state keeps it, the mode's exit hides it", function()
    assert.are.same({ true }, { modehint.trigger(K, false, "key") })
    assert.are.same({ false }, { modehint.trigger(K, true, "key") })
    assert.are.same({ true }, { modehint.trigger(K, true, "state") })
    assert.are.same({ false }, { modehint.trigger(K, false, "enter") })
    assert.are.same({ false }, { modehint.trigger(K, true, "exit") })
    assert.are.same({ false }, { modehint.trigger(K, false, "timeout") })
  end)

  it("always and off are not panels", function()
    assert.is_false(modehint.panel({ show = "always" }))
    assert.is_false(modehint.panel(false))
    assert.is_true(modehint.panel(T))
    assert.is_true(modehint.panel(K))
  end)
end)

describe("modehint.columns", function()
  local function items(n)
    local out = {}
    for i = 1, n do out[i] = { key = tostring(i), label = "x" } end
    return out
  end

  it("fills a column top to bottom, then the next", function()
    local cols = modehint.columns(items(5), 2)
    assert.are.equal(3, #cols)
    assert.are.same({ "1", "2" }, { cols[1][1].key, cols[1][2].key })
    assert.are.same({ "5" }, { cols[3][1].key })
  end)

  it("rows_for spreads n keys over the columns the width allows", function()
    assert.are.equal(4, modehint.rows_for(12, 3))
    assert.are.equal(5, modehint.rows_for(13, 3))
    assert.are.equal(1, modehint.rows_for(2, 5))
    assert.are.equal(12, modehint.rows_for(12, 0))  -- no room: one column
    assert.are.equal(1, modehint.rows_for(0, 3))
  end)
end)

describe("modehint.leaves docs rows (#272)", function()
  local docs = {
    a = { fn, label = "one", row = "`a` / `b`", doc = "one or two" },
    b = { fn, label = "two", row = "`a` / `b`" },
    d = { label = "cut", row = "`d{motion}`", doc = "cut", d = { fn, label = "cut line" },
          patterns = { { "%a", fn, label = "cut to", doc = "pattern doc" } } },
    m = { label = "mark", patterns = { { "%a", fn, label = "set mark", row = "`m{a-z}`" } } },
  }

  it("passes an entry's doc, row and the entry itself on", function()
    local got = {}
    for _, l in ipairs(modehint.leaves(docs)) do got[table.concat(l.keys, " ")] = l end
    assert.are.equal("one or two", got.a.doc)
    assert.are.equal("`a` / `b`", got.b.row)
    assert.are.equal(docs.b, got.b.entry)
    assert.are.equal("`m{a-z}`", got["m a-z"].row)
    assert.is_nil(got["m a-z"].entry)
  end)

  it("walks a sub-state with a doc or row only without opts.rows", function()
    local walked, rows = {}, {}
    for _, l in ipairs(modehint.leaves(docs)) do walked[#walked + 1] = table.concat(l.keys, " ") end
    for _, l in ipairs(modehint.leaves(docs, { rows = true })) do rows[#rows + 1] = table.concat(l.keys, " ") end
    assert.are.same({ "a", "b", "d d", "d a-z", "m a-z" }, walked)
    assert.are.same({ "a", "b", "d", "m a-z" }, rows)
  end)
end)

describe("modehint.palette_wait (#511)", function()
  local kh = { show = "palette", timeout = 800, key = "F1" }
  local info = { mode = "normal", table = kt, pending = "", keys = {} }

  it("waits timeout ms after a mode is entered, a sub-state opens or a key is typed", function()
    for _, ev in ipairs({ "enter", "state", "keys" }) do
      assert.are.equal(0.8, modehint.palette_wait(kh, ev, info), ev)
    end
  end)
  it("has no wait on exit, a timeout or another show", function()
    assert.is_nil(modehint.palette_wait(kh, "exit", info))
    assert.is_nil(modehint.palette_wait(kh, "timeout", info))
    for _, show in ipairs({ "timeout", "key", "always" }) do
      assert.is_nil(modehint.palette_wait({ show = show, timeout = 600 }, "enter", info))
    end
    assert.is_nil(modehint.palette_wait(true, "enter", info))
    assert.is_nil(modehint.palette_wait(false, "enter", info))
  end)
  it("is off for the query's own normal mode and for a table with no key to feed", function()
    assert.is_nil(modehint.palette_wait(kh, "enter", { mode = "cmdline", table = kt }))
    assert.is_nil(modehint.palette_wait(kh, "enter", nil))
    assert.is_nil(modehint.palette_wait(kh, "enter", { mode = "x", table = { label = "x", y = fn } }))
  end)
  it("counts a sub-state's keys, and not a pattern-only table", function()
    assert.are.equal(0.8, modehint.palette_wait(kh, "state", { mode = "normal", table = kt.t, pending = "t" }))
    assert.is_nil(modehint.palette_wait(kh, "state", { mode = "normal", pending = "g",
      table = { label = "g", patterns = { { "%d", fn, label = "n" } } } }))
  end)
end)

describe("modehint taps (#465)", function()
  local function presses(items)
    local out = {}
    for i, it in ipairs(items) do out[i] = it.press or false end
    return out
  end
  it("gives each strip item the keyname a tap feeds; a pattern has none", function()
    local s = modehint.strip({ table = kt.g, pending = "g", keys = { "g" }, label = "go" })
    assert.are.same({ "g", false, "Escape", "?" }, presses(s.items))
    local t = { label = "m", ["*"] = { fn, label = "any" }, ["%*"] = { fn, label = "star" } }
    assert.are.same({ "*", false, "Escape", "?" },
      presses(modehint.strip({ table = t, pending = "", keys = {} }).items))
  end)

  describe("hit", function()
    -- two lines: items 1-2 (10 + 4 + 20 = 34 wide), item 3 (30); box 100, line 10
    local widths, sep, rows = { 10, 20, 30 }, 4, { { 1, 2 }, { 3, 3 } }
    it("finds the item in a centred line", function()
      -- line 1 starts at (100 - 34) / 2 = 33
      assert.are.equal(1, modehint.hit(widths, sep, rows, 10, 100, 33, 5))
      assert.are.equal(1, modehint.hit(widths, sep, rows, 10, 100, 42.9, 0))
      assert.are.equal(2, modehint.hit(widths, sep, rows, 10, 100, 47, 9))
      -- line 2 starts at 35
      assert.are.equal(3, modehint.hit(widths, sep, rows, 10, 100, 50, 15))
    end)
    it("misses a separator, the margins and past the lines", function()
      assert.is_nil(modehint.hit(widths, sep, rows, 10, 100, 44, 5))
      assert.is_nil(modehint.hit(widths, sep, rows, 10, 100, 32, 5))
      assert.is_nil(modehint.hit(widths, sep, rows, 10, 100, 67, 5))
      assert.is_nil(modehint.hit(widths, sep, rows, 10, 100, 50, 25))
      assert.is_nil(modehint.hit(widths, sep, rows, 10, 100, 50, -1))
    end)
  end)

  it("line_at splits a column into equal lines", function()
    assert.are.equal(1, modehint.line_at(0, 30, 3))
    assert.are.equal(2, modehint.line_at(10, 30, 3))
    assert.are.equal(3, modehint.line_at(29.9, 30, 3))
    assert.is_nil(modehint.line_at(30, 30, 3))
    assert.is_nil(modehint.line_at(-1, 30, 3))
    assert.is_nil(modehint.line_at(5, 30, 0))
  end)
end)

describe("modehint strip margins", function()
  local density = require("vimado.density")
  -- palette.px at a DPI, normal density: chrome_scale is dpi / 96
  local function px_at(dpi) return function(n) return density.px(n, dpi / 96) end end

  it("adds the margin twice as drawn, where px(28) alone rounds short", function()
    local px = px_at(100)
    -- 14 rounds up on its own at 100 dpi: 15 + 15 is 30, px(28) only 29
    assert.are.equal(15, modehint.margin(px))
    assert.are.equal(29, px(28))
    assert.are.equal(230, modehint.outer_width(200, px))
    assert.are.equal(200, modehint.inner_width(230, px))
  end)

  it("keeps the text's whole width inside the margins at every DPI", function()
    for _, dpi in ipairs({ 96, 100, 120, 144, 168 }) do
      local px = px_at(dpi)
      local outer = modehint.outer_width(311, px)
      assert.are.equal(311, outer - 2 * modehint.margin(px), dpi)
      assert.are.equal(311, modehint.inner_width(outer, px), dpi)
      assert.are.equal(1280 - 2 * 12 - 2 * modehint.margin(px), modehint.room(1280, 12, px), dpi)
    end
  end)

  it("hits the last item at the text's right edge", function()
    local px = px_at(100)
    local widths, sep = { 40, 60 }, 10
    local rows = modehint.wrap(widths, sep, modehint.room(1280, 12, px))
    local bar_w = modehint.outer_width(110, px)
    local box_w = modehint.inner_width(bar_w, px)
    -- a tap 1 px inside the bar's right margin's start: still the last item
    local x = bar_w - modehint.margin(px) - 1
    assert.are.equal(2, modehint.hit(widths, sep, rows, 10, box_w, x - modehint.margin(px), 5))
    assert.is_nil(modehint.hit(widths, sep, rows, 10, box_w, x + 1 - modehint.margin(px), 5))
  end)
end)
