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
    assert.are.same({ "g…=go", "h=focus left", "t…=tag", "esc=leave" }, pairs_of(s.items))
    assert.is_nil(s.head)
  end)
  it("shows the open sub-state's keys under a head, esc going back", function()
    local s = modehint.strip({ table = kt.t, pending = "t", keys = { "t" }, label = "tag" })
    assert.are.same({ "t", "tag" }, { s.head.key, s.head.label })
    assert.are.same({ ".=wider master", "l=next layout", "esc=back" }, pairs_of(s.items))
  end)
  it("shows a count in the head and a pattern as a range", function()
    local s = modehint.strip({ table = kt.g, pending = "3g", keys = { "g" }, label = "go" })
    assert.are.equal("3g", s.head.key)
    assert.are.same({ "g=first client", "0-9=view tag n", "esc=back" }, pairs_of(s.items))
  end)
  it("shows letters as a-z, chords vim-style, a catch-all as {c} and an exact pattern as its key", function()
    local t = { label = "m", ["Control+w"] = { fn, label = "w" }, ["*"] = { fn, label = "any" },
      patterns = { { "%a", fn, label = "mark" }, { "%*", fn, label = "star" } } }
    local s = modehint.strip({ table = t, pending = "", keys = {}, label = "m" })
    assert.are.same({ "{c}=any", "^W=w", "a-z=mark", "*=star", "esc=leave" }, pairs_of(s.items))
  end)
  it("keeps a table's own Escape instead of adding one", function()
    local t = { label = "m", Escape = { fn, label = "close" }, a = { fn, label = "a" } }
    assert.are.same({ "esc=close", "a=a" }, pairs_of(modehint.strip({ table = t, pending = "", keys = {} }).items))
  end)
  it("reads a press/release pair's label", function()
    local t = { label = "m", a = { press = { fn, label = "down" }, release = fn } }
    assert.are.same({ "a=down", "esc=leave" }, pairs_of(modehint.strip({ table = t, pending = "", keys = {} }).items))
  end)
end)

describe("modehint.leaves", function()
  it("flattens sub-states to the keys to press", function()
    local got = {}
    for _, l in ipairs(modehint.leaves(kt)) do got[#got + 1] = table.concat(l.keys, " ") .. "=" .. l.label end
    assert.are.same({ "g g=first client", "g 0-9=view tag n", "h=focus left", "t .=wider master", "t l=next layout" }, got)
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
