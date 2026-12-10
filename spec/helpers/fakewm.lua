-- spec/helpers/fakewm.lua — a small stand-in for awesome's tags, clients and
-- signals, enough to run vimado/liner and vimado/modes/operate under busted
-- (spec/helpers/awesome_mock.lua stubs widgets, not a tag/client model).
-- Follows awful 4.3 where these modules rely on it: c:tags(list) emits
-- untagged / tagged; t:delete(fallback) moves the clients it alone holds.
--
--   local W = require("spec.helpers.fakewm").install()  -- in before_each
--   local s = W.screen(2)          -- a screen with 2 lines, line 1 viewed
--   local a = W.client(s, { 2 })   -- a client on line 2
--   W.flush()                      -- run the queued delayed calls
--   W.uninstall()                  -- in after_each: globals and modules back
local F = {}

local SAVED_GLOBALS = { "client", "tag", "awesome", "screen" }
local MODULES = { "awful", "gears", "naughty", "vimado.config", "vimado.aux", "vimado.layouts",
  "vimado.settings", "vimado.modes.cmd", "vimado.liner", "vimado.modes.operate" }

local function bus()
  local handlers = {}
  return {
    connect_signal = function(name, fn)
      handlers[name] = handlers[name] or {}
      table.insert(handlers[name], fn)
    end,
    disconnect_signal = function(name, fn)
      for i, h in ipairs(handlers[name] or {}) do
        if h == fn then table.remove(handlers[name], i); return end
      end
    end,
    emit_signal = function(name, ...)
      for _, fn in ipairs(handlers[name] or {}) do fn(...) end
    end,
  }
end

function F.install()
  local W = { saved = {}, queue = {}, clients = {}, next_id = 100 }
  for _, k in ipairs(SAVED_GLOBALS) do W.saved[k] = _G[k] end
  W.saved_modules = {}
  for _, m in ipairs(MODULES) do W.saved_modules[m] = package.loaded[m]; package.loaded[m] = nil end

  local cbus, tbus, abus = bus(), bus(), bus()
  W.config = { max_lines = 20 }

  _G.client = {
    connect_signal = cbus.connect_signal,
    disconnect_signal = cbus.disconnect_signal,
    emit_signal = cbus.emit_signal,
    focus = nil,
    get = function(s)
      local out = {}
      for _, c in ipairs(W.clients) do
        if c.valid and (s == nil or c.screen == s) then out[#out + 1] = c end
      end
      return out
    end,
  }
  _G.tag = { connect_signal = tbus.connect_signal, emit_signal = tbus.emit_signal }
  _G.awesome = { startup = false, connect_signal = abus.connect_signal,
    disconnect_signal = abus.disconnect_signal, emit_signal = abus.emit_signal }

  local function position(t)
    for i, x in ipairs(t.screen.tags) do if x == t then return i end end
  end

  local tag_mt = {}
  tag_mt.__index = function(t, k)
    if k == "index" then return rawget(t, "activated") and position(t) or nil end
    return tag_mt[k]
  end
  tag_mt.__newindex = function(t, k, v)
    -- awesome keeps "" as nil; count writes (liner must not rewrite a title)
    if k == "name" then
      W.name_writes = (W.name_writes or 0) + 1
      rawset(t, k, v ~= "" and v or nil)
      return
    end
    if k == "index" then
      local tags = t.screen.tags
      table.remove(tags, position(t))
      table.insert(tags, v, t)
      return
    end
    rawset(t, k, v)
  end
  function tag_mt.clients(t)
    local out = {}
    for _, c in ipairs(W.clients) do
      if c.valid and c:has(t) then out[#out + 1] = c end
    end
    return out
  end
  function tag_mt.emit_signal() end
  function tag_mt.view_only(t)
    for _, x in ipairs(t.screen.tags) do rawset(x, "selected", x == t) end
  end
  -- awful 4.3: refuses when a client it alone holds has nowhere to go
  function tag_mt.delete(t, fallback)
    for _, c in ipairs(t:clients()) do
      if #c._tags == 1 and not fallback then return false end
    end
    for _, c in ipairs(t:clients()) do
      local keep = {}
      for _, x in ipairs(c._tags) do if x ~= t then keep[#keep + 1] = x end end
      if #keep == 0 then keep = { fallback } end
      c:tags(keep)
    end
    table.remove(t.screen.tags, position(t))
    rawset(t, "activated", false)
    return true
  end

  local function new_tag(s, name)
    local t = setmetatable({}, tag_mt)
    rawset(t, "screen", s)
    rawset(t, "activated", true)
    rawset(t, "selected", false)
    rawset(t, "name", name ~= "" and name or nil)
    return t
  end

  local client_mt = {}
  client_mt.__index = client_mt
  function client_mt.has(c, t)
    for _, x in ipairs(c._tags) do if x == t then return true end end
    return false
  end
  function client_mt.tags(c, list)
    if list == nil then return { table.unpack(c._tags) } end
    local old = c._tags
    c._tags = { table.unpack(list) }
    for _, t in ipairs(old) do if not c:has(t) then cbus.emit_signal("untagged", c, t) end end
    for _, t in ipairs(c._tags) do
      local was = false
      for _, x in ipairs(old) do if x == t then was = true end end
      if not was then cbus.emit_signal("tagged", c, t) end
    end
  end
  function client_mt.toggle_tag(c, t)
    local list = c:tags()
    if c:has(t) then
      for i, x in ipairs(list) do if x == t then table.remove(list, i); break end end
    else
      list[#list + 1] = t
    end
    c:tags(list)
  end
  function client_mt.swap(a, b)
    local ia, ib
    for i, c in ipairs(W.clients) do
      if c == a then ia = i elseif c == b then ib = i end
    end
    W.clients[ia], W.clients[ib] = b, a
  end
  function client_mt.isvisible(c)
    if c.hidden then return false end
    for _, t in ipairs(c._tags) do if t.selected then return true end end
    return false
  end
  function client_mt.emit_signal(c, name)
    if name == "request::activate" then _G.client.focus = c end
  end
  function client_mt.move_to_screen(c, s) c.screen = s end

  W.warnings = {}
  package.loaded["gears"] = {
    timer = { delayed_call = function(fn) W.queue[#W.queue + 1] = fn end },
    debug = { print_warning = function(msg) W.warnings[#W.warnings + 1] = msg end },
  }
  package.loaded["naughty"] = { notify = function(args) W.toast = args end }
  package.loaded["awful"] = {
    tag = { add = function(name, props)
      local s = props.screen
      local t = new_tag(s, name)
      rawset(t, "layout", props.layout)
      table.insert(s.tags, t)
      return t
    end },
    client = {
      getmaster = function(s)
        for _, c in ipairs(_G.client.get(s)) do if c:isvisible() then return c end end
      end,
      tiled = function(s)
        local out = {}
        for _, c in ipairs(_G.client.get(s)) do if c:isvisible() and not c.floating then out[#out + 1] = c end end
        return out
      end,
      focus = { filter = function(c) return c end },
    },
    screen = { focused = function() return W.screens and W.screens[1] end },
  }
  package.loaded["vimado.config"] = W.config
  package.loaded["vimado.aux"] = {
    mode = function() return { orient = "vertical" } end,
    primary_tag = function(s)
      for _, t in ipairs(s.tags) do if t.selected then return t end end
    end,
  }
  package.loaded["vimado.layouts"] = { resolve = function() return "tile" end }
  package.loaded["vimado.settings"] = { tag_layout = function() return "tile" end }

  -- n lines (tags), line 1 viewed
  function W.screen(n)
    local s = setmetatable({ valid = true, tags = {}, index = 1, geometry = { width = 1440, height = 900 } }, { __index = function(s, k)
      if k ~= "selected_tags" then return nil end
      local out = {}
      for _, t in ipairs(s.tags) do if t.selected then out[#out + 1] = t end end
      return out
    end })
    for _ = 1, n do
      local t = new_tag(s, "")
      rawset(t, "vimado_line", true) -- made by vimado/liner, as every line is
      table.insert(s.tags, t)
    end
    rawset(s.tags[1], "selected", true)
    W.screens = W.screens or {}
    W.screens[#W.screens + 1] = s
    return s
  end

  -- a client on lines `at` (indexes of s.tags) of s
  function W.client(s, at, props)
    W.next_id = W.next_id + 1
    local c = setmetatable({ window = W.next_id, valid = true, screen = s, _tags = {},
      hidden = false, class = "app" .. W.next_id }, client_mt)
    for k, v in pairs(props or {}) do c[k] = v end
    for _, i in ipairs(at) do c._tags[#c._tags + 1] = s.tags[i] end
    W.clients[#W.clients + 1] = c
    return c
  end

  -- the client closes: unmanage, then it is gone (its tags with it)
  function W.close(c)
    cbus.emit_signal("unmanage", c)
    c.valid = false
  end

  -- vimado/modes/cmd's snapshot over the fake: one line per tag, its words the
  -- clients in client.get order; the cursor on the viewed line
  local document_line = function(s, t)
    local words = {}
    for _, c in ipairs(_G.client.get(s)) do
      if c:has(t) then
        words[#words + 1] = { id = c.window, class = c.class, name = c.name, hidden = c.vimado_cut or c.hidden or false }
      end
    end
    return { words = words, name = t.vimado_name, pinned = t.vimado_pinned }
  end
  package.loaded["vimado.modes.cmd"] = {
    snapshot = function(s)
      local doc, by_id, cur = { lines = {} }, {}, { line = 1 }
      for i, t in ipairs(s.tags) do
        doc.lines[i] = document_line(s, t)
        if t.selected then cur.line = i end
      end
      for _, c in ipairs(_G.client.get(s)) do by_id[c.window] = c end
      cur.word = _G.client.focus and _G.client.focus.window
      return doc, cur, by_id
    end,
    record_jump = function() end,
    insert = function() end,
  }

  function W.flush()
    while #W.queue > 0 do table.remove(W.queue, 1)() end
  end

  function W.uninstall()
    for _, k in ipairs(SAVED_GLOBALS) do _G[k] = W.saved[k] end
    for _, m in ipairs(MODULES) do package.loaded[m] = W.saved_modules[m] end
  end

  return W
end

return F
