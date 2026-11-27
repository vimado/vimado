local states = require("vimado.states")

local theme = {
  border_normal = "#normal", border_focus = "#focus",
  border_urgent = "#urgent", border_marked = "#marked", border_agent = "#agent",
}

describe("states.border", function()
  it("is normal for a plain unfocused client", function()
    assert.are.equal("#normal", states.border({}, false, theme))
  end)
  it("is urgent for an urgent client", function()
    assert.are.equal("#urgent", states.border({ urgent = true }, false, theme))
  end)
  it("is marked for a marked client", function()
    assert.are.equal("#marked", states.border({ marked = true }, false, theme))
  end)
  it("prefers urgent over marked", function()
    assert.are.equal("#urgent", states.border({ urgent = true, marked = true }, false, theme))
  end)
  it("flashes the agent border over urgent and marked, never over focus", function()
    assert.are.equal("#agent", states.border({ vimado_agent = true, urgent = true, marked = true }, false, theme))
    assert.are.equal("#focus", states.border({ vimado_agent = true }, true, theme))
  end)
  it("lets focus win over urgent and marked", function()
    assert.are.equal("#focus", states.border({ urgent = true, marked = true }, true, theme))
  end)
end)

describe("states.tag_urgent", function()
  local function tag(clients) return { clients = function() return clients end } end
  it("is false on an empty tag", function()
    assert.is_false(states.tag_urgent(tag({})))
  end)
  it("is false when no client is urgent", function()
    assert.is_false(states.tag_urgent(tag({ {}, { urgent = false } })))
  end)
  it("is true when any client is urgent", function()
    assert.is_true(states.tag_urgent(tag({ {}, { urgent = true } })))
  end)
  it("ignores a client cut into a register (#191)", function()
    assert.is_false(states.tag_urgent(tag({ { urgent = true, vimado_cut = true } })))
  end)
end)

describe("states.tag_occupied", function()
  local function tag(clients) return { clients = function() return clients end } end
  it("counts the clients not cut into a register", function()
    assert.is_false(states.tag_occupied(tag({})))
    assert.is_false(states.tag_occupied(tag({ { vimado_cut = true } })))
    assert.is_true(states.tag_occupied(tag({ { vimado_cut = true }, {} })))
  end)
end)

describe("states.border with a mode colour", function()
  it("takes the mode colour on the focused client only", function()
    assert.are.equal("#mode", states.border({}, true, theme, "#mode"))
    assert.are.equal("#urgent", states.border({ urgent = true }, false, theme, "#mode"))
  end)
end)

describe("states.border frozen (#169)", function()
  local t = { border_normal = "#normal", border_focus = "#focus", border_urgent = "#urgent",
    border_marked = "#marked", border_agent = "#agent", border_frozen = "#frozen" }
  it("paints a frozen client with the frozen border", function()
    assert.are.equal("#frozen", states.border({ vimado_frozen = true }, false, t))
  end)
  it("ranks frozen over agent, urgent and marked", function()
    assert.are.equal("#frozen",
      states.border({ vimado_frozen = true, vimado_agent = true, urgent = true, marked = true }, false, t))
  end)
  it("keeps focus on top: the client you type into reads as focused", function()
    assert.are.equal("#focus", states.border({ vimado_frozen = true }, true, t))
  end)
end)

describe("states.dashes", function()
  it("cuts nothing without a border or a pattern", function()
    assert.are.same({}, states.dashes(100, 50, 0, 6, 4))
    assert.are.same({}, states.dashes(100, 50, 2, 0, 4))
  end)
  it("leaves the corners solid and cuts only inside the border band", function()
    local w, h, bw = 100, 60, 3
    local W, H = w + 2 * bw, h + 2 * bw
    local cuts = states.dashes(w, h, bw, 8, 5)
    assert.is_true(#cuts > 0)
    for _, r in ipairs(cuts) do
      local x, y, cw, ch = table.unpack(r)
      assert.is_true(x >= 0 and y >= 0 and x + cw <= W and y + ch <= H)
      local top, bottom = y == 0 and ch == bw, y == H - bw and ch == bw
      local left, right = x == 0 and cw == bw, x == W - bw and cw == bw
      assert.is_true(top or bottom or left or right)
      if top or bottom then assert.is_true(x >= bw and x + cw <= W - bw) end
      if left or right then assert.is_true(y >= bw and y + ch <= H - bw) end
    end
  end)
  it("dashes the top edge with the given period", function()
    local cuts = states.dashes(100, 60, 2, 8, 4)
    local tops = {}
    for _, r in ipairs(cuts) do if r[2] == 0 then tops[#tops + 1] = r end end
    assert.are.same({ 10, 0, 4, 2 }, tops[1])
    assert.are.same({ 22, 0, 4, 2 }, tops[2])
  end)
end)
