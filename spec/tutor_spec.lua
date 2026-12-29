-- spec/tutor_spec.lua — vimado tutor (#271): lesson data, the checker, and
-- every step's solution through the live normal keytable, so a rebinding
-- fails here instead of the tutor teaching a stale key (ADR 0018).
local tutor = require("vimado.tutor")
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")
local document = require("vimado.document")
local visualmode = require("vimado.visualmode")
local clientmode = require("vimado.clientmode")
local bindings = require("vimado.bindings")

-- view lines -> a vimado/document snapshot (ids are titles), cursor
local function doc_of(lines, cursor, classes)
  local doc, cur = { lines = {} }, nil
  for i, l in ipairs(lines) do
    local words = {}
    for j, t in ipairs(l) do
      words[j] = { id = t, name = t, class = classes and classes[t] or "XTerm" }
      if t == cursor then cur = { line = i, word = t } end
    end
    doc.lines[i] = { words = words }
  end
  return doc, cur or { line = 1 }
end

describe("vimado tutor lessons", function()
  it("are well formed", function()
    local ids = {}
    assert.is_true(#tutor.LESSONS >= 5)
    for _, l in ipairs(tutor.LESSONS) do
      assert.is_nil(ids[l.id], l.id)
      ids[l.id] = true
      local seen = {}
      for _, line in ipairs(l.setup) do
        for _, w in ipairs(line) do
          -- argv puts words in sh -c: letters only
          assert.truthy(w:match("^%l+$"), l.id .. ": " .. w)
          assert.is_nil(seen[w], l.id .. ": duplicate word " .. w)
          seen[w] = true
        end
      end
      assert.is_true(seen[l.cursor], l.id .. ": cursor")
      for i, st in ipairs(l.steps) do
        local name = l.id .. " step " .. i
        assert.is_string(st.text, name)
        assert.truthy(st.goal.lines or st.goal.cursor or st.goal.test, name .. ": empty goal")
        assert.is_true(#st.solution > 0, name)
        assert.is_true(#st.solution <= st.par, name .. ": solution over par")
        if st.goal.cursor then assert.is_true(seen[st.goal.cursor], name .. ": cursor word") end
      end
    end
  end)

  it("are found by id or number", function()
    assert.are.equal("words", tutor.find("words").id)
    assert.are.equal("lines", tutor.find("2").id)
    assert.is_nil(tutor.find("nope"))
    assert.is_nil(tutor.find("99"))
  end)
end)

describe("vimado tutor checker", function()
  local lesson = {
    setup = { { "the", "fox" }, { "jumps" } },
    steps = {
      { goal = { cursor = "fox" }, par = 1, hints = {} },
      { goal = { lines = { { "the", "*", "fox" }, { "jumps" } } }, par = 1, hints = {} },
      { goal = { cursor = "jumps" }, par = 1, hints = { "one", "two" } },
    },
  }

  it("views a snapshot by title: hidden words and empty lines dropped", function()
    local doc = { lines = {
      { words = { { id = 1, name = "the" }, { id = 2, name = "fox", hidden = true } } },
      { words = {} },
      { words = { { id = 3, name = "jumps" }, { id = 4, name = "pin", sticky = true } } },
    } }
    local v = tutor.view(doc, { line = 3, word = 3 })
    assert.are.same({ { "the" }, { "jumps" } }, v.lines)
    assert.are.equal("jumps", v.cursor)
    assert.is_nil(tutor.view(doc, { line = 2 }).cursor)
  end)

  it("views inks, folds and the runner's props per kept line, by title", function()
    local doc = { lines = {
      { words = { { id = 1, name = "the" } }, ink = "red", fold = 3, closed = true },
      { words = {}, ink = "red" },
      { words = { { id = 2, name = "fox" } }, ink = "blue" },
    } }
    local v = tutor.view(doc, nil, { [2] = { floating = true, mark = "a" } })
    assert.are.same({ "red", "blue" }, v.inks)
    assert.are.same({ { id = 3, closed = true }, false }, v.folds)
    assert.are.same({ fox = { floating = true, mark = "a" } }, v.props)
  end)

  it("tests a goal's predicate on top of the lines", function()
    local l = { setup = { { "the" } }, steps = { { goal = { test = function(v) return v.props.the.ontop end } } } }
    local lines = { { "the" } }
    assert.is_true(tutor.check(l, 1, { lines = lines, props = { the = { ontop = true } } }))
    assert.is_false(tutor.check(l, 1, { lines = lines, props = { the = { ontop = false } } }))
    assert.is_false(tutor.check(l, 1, { lines = { { "the" }, { "x" } }, props = { the = { ontop = true } } }))
  end)

  it("checks the cursor and keeps the lines a motion step must not change", function()
    assert.is_true(tutor.check(lesson, 1, { lines = { { "the", "fox" }, { "jumps" } }, cursor = "fox" }))
    assert.is_false(tutor.check(lesson, 1, { lines = { { "the", "fox" }, { "jumps" } }, cursor = "the" }))
    -- at fox, but the lines were joined
    assert.is_false(tutor.check(lesson, 1, { lines = { { "the", "fox", "jumps" } }, cursor = "fox" }))
  end)

  it("matches * to a window that isn't a lesson word", function()
    assert.is_true(tutor.check(lesson, 2, { lines = { { "the", "xterm", "fox" }, { "jumps" } } }))
    assert.is_false(tutor.check(lesson, 2, { lines = { { "the", "jumps", "fox" }, {} } }))
    assert.is_false(tutor.check(lesson, 2, { lines = { { "the", "fox" }, { "jumps" } } }))
    -- a later motion step keeps step 2's lines
    assert.is_true(tutor.check(lesson, 3, { lines = { { "the", "x", "fox" }, { "jumps" } }, cursor = "jumps" }))
    assert.is_false(tutor.check(lesson, 3, { lines = { { "the", "fox" }, { "jumps" } }, cursor = "jumps" }))
  end)

  it("explains a wrong move", function()
    local a = { lines = { { "the", "fox" }, { "jumps" } }, cursor = "the" }
    assert.is_nil(tutor.explain(a, { lines = a.lines, cursor = "fox" }))
    assert.truthy(tutor.explain(a, { lines = { { "the", "fox", "jumps" } } }):find("joined"))
    assert.truthy(tutor.explain(a, { lines = { { "the" }, { "jumps" } } }):find("fox was cut"))
    assert.truthy(tutor.explain(a, { lines = { { "the", "fox" }, { "jumps" }, { "fox" } } }):find("two lines"))
    assert.truthy(tutor.explain(a, { lines = { { "the", "fox", "xterm" }, { "jumps" } } }):find("new window"))
    assert.truthy(tutor.explain(a, { lines = { { "fox", "the" }, { "jumps" } } }):find("moved"))
    -- a lesson word put back isn't a new window
    local cut = { lines = { { "the" }, { "jumps" } } }
    assert.truthy(tutor.explain(cut, a, { fox = true }):find("fox came back"))
  end)

  it("scores against par and hints from twice par", function()
    assert.are.equal("done in 4 keys (par 3)", tutor.score(4, 3))
    assert.are.equal("done in 1 key (par 1)", tutor.score(1, 1))
    local st = lesson.steps[3]
    assert.is_nil(tutor.hint(st, 1))
    assert.are.equal("one", tutor.hint(st, 2))
    assert.are.equal("two", tutor.hint(st, 3))
    assert.are.equal("two", tutor.hint(st, 9))
    assert.is_nil(tutor.hint(lesson.steps[1], 9))
  end)

  it("draws a word with figlet, else in a large font", function()
    local f = tutor.argv("fox", true)
    assert.are.same({ "xterm", "-T", "fox" }, { f[1], f[2], f[3] })
    assert.truthy(f[#f]:find("^figlet fox;"))
    local p = tutor.argv("fox", false)
    assert.truthy(table.concat(p, " "):find("-fs 40", 1, true))
    assert.truthy(p[#p]:find("fox; exec sleep", 1, true))
    assert.are.same({ "-T", "fox", "-class", "Mammal" }, { table.unpack(tutor.argv("fox", true, "Mammal"), 2, 5) })
  end)
end)

describe("vimado tutor solutions through the keytables", function()
  -- every step's keys, fed as vimado/modes.lua does: normal's keytable, visual's
  -- and client mode's once their key enters them, a lesson in insert mode's
  -- globals (mod + the key, vimado/bindings.lua) as run_once feeds them. The
  -- stubs record the actions ({ name, first string arg }) and move a document
  -- cursor for motions, so motion steps are replayed to their goal until a
  -- step changes what the stub can't model; make test-integration-tutor
  -- replays every step in awesome.
  for _, lesson in ipairs(tutor.LESSONS) do
    it(lesson.id, function()
      local calls = {}
      local doc, cur = doc_of(lesson.setup, lesson.cursor, lesson.classes)
      local replay = true
      local enter  -- the mode an action entered
      local function record(name, a)
        calls[#calls + 1] = type(a) == "string" and { name, a } or { name }
      end
      local function recorder(t)
        return setmetatable(t, { __index = function(_, name) return function(a) record(name, a) end end })
      end
      local cmd = recorder({
        motion = function(name, count, arg)
          record("motion", name)
          if replay then cur = document.motions[name](doc, cur, count, arg) or cur end
        end,
        operate = function(op)
          record("operate", op)
          return function() record("undo") end
        end,
        repeat_change = function()
          record("repeat_change")
          return function() record("undo") end
        end,
        visual = function(k) record("visual", k); enter = "visual" end,
        client_mode = function() record("client_mode"); enter = "client" end,
      })
      local kt = normal.keytable(cmd)
      local modes = {
        visual = visualmode.keytable({
          motion = cmd.motion, object = cmd.motion, toggle = function() end, kind = function() end,
          operate = function(op) return cmd.operate(op) end,
        }, {}),
        client = clientmode.keytable(recorder({})),
      }
      local globals = {}
      for _, e in ipairs(bindings.derived(kt)) do globals[e.global] = e.keys end
      local st = modal.start(kt, { name = "normal" })
      for i, step in ipairs(lesson.steps) do
        local name = lesson.id .. " step " .. i
        calls = {}
        for _, k in ipairs(step.solution) do
          local path = { k }
          if k:match("^mod%+") then
            path = assert(globals[k], name .. ": no global " .. k)
            st = modal.start(kt, { name = "normal", undo = st.undo, once = true })
          elseif not st.active then
            st = modal.start(kt, { name = "normal", undo = st.undo })
          end
          for _, p in ipairs(path) do
            local mods, key = modal.split(p)
            local actions
            st, actions = modal.feed(st, mods, key, "press")
            assert.is_falsy(st.miss, name .. ": " .. k .. " is unbound")
            for _, a in ipairs(actions) do
              if a.kind == "run" then st = modal.record(st, a.fn(a.ctx))
              elseif a.kind == "undo" then a.fn() end
            end
            if enter then
              st, enter = modal.start(modes[enter], { name = enter, undo = st.undo }), nil
            end
          end
        end
        -- a once-run (mod+w x) exits with its path still in the state
        assert.are.equal("", st.active and modal.pending(st) or "", name .. ": keys left pending")
        assert.are.same(step.calls, calls, name)
        -- the stub models motions only: stop at a step that did anything else
        for _, c in ipairs(calls) do if c[1] ~= "motion" then replay = false end end
        if replay and step.goal.cursor then
          local v = tutor.view(doc, cur)
          v.lines = tutor.expected(lesson, i)
          assert.is_true(tutor.check(lesson, i, v), name .. ": ends on " .. tostring(v.cursor))
        end
      end
    end)
  end
end)

-- Xephyr's Ctrl+Shift grab: without it the host's own keys win
describe("the host's keyboard", function()
  it("reads the grab from Xephyr's window title", function()
    assert.is_false(tutor.grabbed('WM_NAME(STRING) = "Xephyr on :7.0 (ctrl+shift grabs mouse and keyboard)"'))
    assert.is_true(tutor.grabbed('WM_NAME(STRING) = "Xephyr on :7.0 (ctrl+shift releases mouse and keyboard)"'))
    assert.is_nil(tutor.grabbed("WM_NAME:  not found."))
  end)

  it("asks until the grab is held, and holds the step back while it is known free", function()
    assert.are.same({ true, true }, { tutor.gate(false, false) })
    assert.are.same({ true, false }, { tutor.gate(false, true) })  -- a key came through
    assert.are.same({ true, false }, { tutor.gate(nil, false) })   -- no xprop: can't tell
    assert.are.same({ false, false }, { tutor.gate(true, false) })
  end)

  it("holds the step back again after a release, whatever keys came before", function()
    assert.are.same({ true, true }, { tutor.gate(false, true, true) })
    assert.are.same({ false, false }, { tutor.gate(true, true, true) })
    assert.are.same({ true, false }, { tutor.gate(nil, true, true) })  -- xprop went: can't tell
  end)

  it("asks for the mode key first wherever a step's keys would reach the window", function()
    local words, vanilla = tutor.find("words"), tutor.find("vanilla")
    assert.is_true(tutor.mode_first(words, "step", nil, false))
    assert.is_false(tutor.mode_first(words, "step", "normal", false))
    assert.is_false(tutor.mode_first(words, "step", "client", false))
    assert.is_false(tutor.mode_first(words, "step", nil, true))  -- the pick list has the keys
    assert.is_false(tutor.mode_first(words, "setup", nil, false))
    assert.is_false(tutor.mode_first(words, "done", nil, false))
    assert.is_false(tutor.mode_first(vanilla, "step", nil, false))  -- insert mode throughout
  end)
end)
