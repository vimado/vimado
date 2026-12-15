-- spec/ai/wibar_pill_spec.lua
--
-- Wiring of vimado/ai/wibar_pill.lua: slot() mounting, the ready/thinking
-- signal bus, manga (still, in words) vs nahui (pulse timer). wibox, gears
-- and the awesome global are local fakes, restored after each test.

local function new_bus()
  local bus = { handlers = {} }
  function bus.connect_signal(name, fn)
    bus.handlers[name] = bus.handlers[name] or {}
    table.insert(bus.handlers[name], fn)
  end
  function bus.disconnect_signal(name, fn)
    local list = bus.handlers[name] or {}
    for i = #list, 1, -1 do
      if list[i] == fn then table.remove(list, i) end
    end
  end
  function bus.emit_signal(name, ...)
    local list = { table.unpack(bus.handlers[name] or {}) }
    for _, fn in ipairs(list) do fn(...) end
  end
  function bus.count(name) return #(bus.handlers[name] or {}) end
  return bus
end

describe("vimado.ai.wibar_pill", function()
  local saved, pill_mod, bus, textboxes, timers, stopped

  before_each(function()
    saved = {
      wibox = package.loaded["wibox"], gears = package.loaded["gears"],
      beautiful = package.loaded["beautiful"], pill = package.loaded["vimado.ai.wibar_pill"],
      ai = package.loaded["vimado.ai"], awesome = _G.awesome, screen = _G.screen,
    }
    bus = new_bus()
    textboxes, timers, stopped = {}, {}, 0
    _G.awesome = bus
    _G.screen = { { dpi = 96 } }

    local function widget() return { emit_signal = function() end } end
    package.loaded["wibox"] = {
      widget = {
        base = { make_widget = widget },
        textbox = function()
          local t = { markup = "" }
          function t:set_markup(m) self.markup = m end
          -- 1 char = 7px, so the longer label is the wider one
          function t:get_preferred_size()
            return #self.markup:gsub("<[^>]*>", ""), 10
          end
          table.insert(textboxes, t)
          return t
        end,
      },
      layout = { fixed = { horizontal = function()
        local l = { children = {} }
        function l:add(w) table.insert(self.children, w) end
        return l
      end } },
      container = {
        margin = function(w) return w end,
        place = function(w) return w end,
        background = function(w)
          local b = { signals = {}, child = w }
          function b:connect_signal(n, fn) self.signals[n] = fn end
          return b
        end,
      },
    }
    package.loaded["gears"] = { timer = function(args)
      local t = { args = args }
      function t:stop() stopped = stopped + 1 end
      table.insert(timers, t)
      return t
    end }
    package.loaded["beautiful"] = { ai = { fg = "#a23f7c", animate = false } }
    package.loaded["vimado.ai"] = nil
    package.loaded["vimado.ai.wibar_pill"] = nil
    pill_mod = require("vimado.ai.wibar_pill")
  end)

  after_each(function()
    package.loaded["wibox"], package.loaded["gears"] = saved.wibox, saved.gears
    package.loaded["beautiful"], package.loaded["vimado.ai"] = saved.beautiful, saved.ai
    package.loaded["vimado.ai.wibar_pill"] = saved.pill
    _G.awesome, _G.screen = saved.awesome, saved.screen
  end)

  -- the textbox holding the "vimado AI" words
  local function label()
    for _, t in ipairs(textboxes) do
      if t.markup:find("vimado AI", 1, true) then return t end
    end
  end

  it("slot() stays empty until the chat is ready, then mounts one pill", function()
    local undo = {}
    local slot = pill_mod.slot(undo)
    assert.equals(0, #slot.children)
    assert.equals(1, bus.count("vimado::ai_ready"))

    bus.emit_signal("vimado::ai_ready", { toggle = function() end })
    assert.equals(1, #slot.children)
    assert.equals(0, bus.count("vimado::ai_ready"))  -- single-shot, no leak
    assert.equals(1, bus.count("vimado::ai_thinking"))
  end)

  it("slot() mounts at once when the chat already exists", function()
    package.loaded["vimado.ai"] = { _chat = { toggle = function() end } }
    local slot = pill_mod.slot({})
    assert.equals(1, #slot.children)
    assert.equals(0, bus.count("vimado::ai_ready"))
  end)

  it("undo drops every handler, mounted or not", function()
    local undo_a, undo_b = {}, {}
    pill_mod.slot(undo_a)                                    -- never mounted
    package.loaded["vimado.ai"] = { _chat = {} }
    pill_mod.slot(undo_b)                                    -- mounted
    for _, f in ipairs(undo_a) do f() end
    for _, f in ipairs(undo_b) do f() end
    assert.equals(0, bus.count("vimado::ai_ready"))
    assert.equals(0, bus.count("vimado::ai_thinking"))
  end)

  it("a pill created mid-request starts thinking", function()
    pill_mod.create({ _loading = true }, { fg = "#a23f7c", animate = false })
    assert.is_truthy(label().markup:find("thinking", 1, true))
  end)

  it("manga says thinking in words, holds still, and keeps its width", function()
    pill_mod.create({}, { fg = "#a23f7c", animate = false })
    local l = label()
    local width = l.forced_width
    assert.is_truthy(l.markup:find(require("vimado.palette").fonts.mono_xs, 1, true))
    assert.equals(#"vimado AI thinking", width)

    bus.emit_signal("vimado::ai_thinking", true)
    assert.is_truthy(l.markup:find("vimado AI thinking", 1, true))
    assert.equals(0, #timers)
    assert.equals(width, l.forced_width)

    bus.emit_signal("vimado::ai_thinking", false)
    assert.is_nil(l.markup:find("thinking", 1, true))
  end)

  it("nahui pulses on a timer and keeps the label", function()
    pill_mod.create({}, { fg = "#b488e8", animate = true })
    bus.emit_signal("vimado::ai_thinking", true)
    assert.equals(1, #timers)
    assert.is_nil(label().markup:find("thinking", 1, true))
    -- no room reserved for words nahui never shows (#495)
    assert.is_nil(label().forced_width)

    bus.emit_signal("vimado::ai_thinking", false)
    assert.is_true(stopped >= 1)
  end)

  it("the dot is the state's colour: ready, thinking, its pulse (#396)", function()
    local p = pill_mod.create({}, { fg = "#b488e8", ready = "#5cc2b3",
      wibar_dot = "#aa0000", wibar_pulse = "#00aa00", animate = true })
    local dot = p.child.children[2].children[1] -- box: rule, row
    bus.emit_signal("vimado::ai_thinking", true)
    assert.equals("#aa0000", dot.color)
    timers[1].args.callback()
    assert.equals("#00aa00", dot.color)
    timers[1].args.callback()
    assert.equals("#aa0000", dot.color)
    bus.emit_signal("vimado::ai_thinking", false)
    assert.equals("#5cc2b3", dot.color)
  end)

  it("destroy() disconnects and stops the pulse", function()
    local p = pill_mod.create({}, { fg = "#b488e8", animate = true })
    bus.emit_signal("vimado::ai_thinking", true)
    p:destroy()
    assert.equals(0, bus.count("vimado::ai_thinking"))
    assert.is_true(stopped >= 1)
  end)
end)
