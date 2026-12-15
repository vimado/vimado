local utf8 = require("vimado.luacompat").utf8
local widgettree = require("vimado.mcp.widgettree")

-- a wibox.hierarchy stand-in: widget, size, device offset, children
local function H(widget, x, y, w, h, children)
  return {
    get_widget = function() return widget end,
    get_size = function() return w, h end,
    get_children = function() return children or {} end,
    get_matrix_to_device = function()
      return { transform_rectangle = function(_, rx, ry, rw, rh) return x + rx, y + ry, rw, rh end }
    end,
  }
end

local function desc(w) return w end  -- the widgets here already are descriptions

describe("mcp.widgettree", function()
  local label = { name = "textbox", text = "dev", font = "Monospace 9", fg = "#1a1a1a" }
  local cell = { name = "background", bg = "#f4f0e6" }
  local block = { name = "fixed", by_id = { cell = { cell }, label = { label } } }
  local tree = H(block, 0, 0, 200, 26, {
    H(cell, 10.4, 0, 30, 26, { H(label, 14.6, 4, 22, 18) }),
    H({ name = "textbox", text = ("t"):rep(500) }, 50, 0, 100, 26),
  })

  it("serializes geometry, ids and the described fields", function()
    local out = widgettree.walk(tree, desc)
    assert.are.equal(4, out.nodes)
    assert.is_false(out.truncated)
    local r = out.root
    assert.are.same({ "fixed", 0, 0, 200, 26 }, { r.name, r.x, r.y, r.width, r.height })
    local c = r.children[1]
    assert.are.same({ "cell", 10, "#f4f0e6" }, { c.id, c.x, c.bg })
    local l = c.children[1]
    assert.are.same({ "label", 15, 4, "dev", "Monospace 9", "#1a1a1a" }, { l.id, l.x, l.y, l.text, l.font, l.fg })
    assert.is_nil(l.children)
  end)

  it("clips text from other programs", function()
    local t = widgettree.walk(tree, desc).root.children[2].text
    assert.are.equal(widgettree.MAX_TEXT + 1, utf8.len(t))  -- the ellipsis
  end)

  it("selects a subtree by id", function()
    local out = widgettree.walk(tree, desc, { id = "cell" })
    assert.are.same({ "cell", 2 }, { out.root.id, out.nodes })
    local _, err = widgettree.walk(tree, desc, { id = "nope" })
    assert.are.equal("no widget with id 'nope'", err)
  end)

  it("takes ids from the wibox's own map", function()
    local root = { name = "align" }
    local out = widgettree.walk(H(root, 0, 0, 1, 1), desc, { by_id = { top = { root } } })
    assert.are.equal("top", out.root.id)
  end)

  it("caps the node count", function()
    local out = widgettree.walk(tree, desc, { max_nodes = 2 })
    assert.are.equal(2, out.nodes)
    assert.is_true(out.truncated)
  end)

  it("withholds a private widget's text unless opts.reveal", function()
    local t = H({ name = "fixed" }, 0, 0, 200, 26, {
      H({ name = "textbox", text = "Inbox: your code is 4242", font = "Monospace 9", private = true }, 0, 0, 100, 26),
      H({ name = "textbox", text = "dev" }, 100, 0, 100, 26),
    })
    local kids = widgettree.walk(t, desc).root.children
    assert.are.same({ nil, true, "Monospace 9", 100 }, { kids[1].text, kids[1].withheld, kids[1].font, kids[1].width })
    assert.are.same({ "dev", nil }, { kids[2].text, kids[2].withheld })
    local shown = widgettree.walk(t, desc, { reveal = true }).root.children[1]
    assert.are.same({ "Inbox: your code is 4242", nil }, { shown.text, shown.withheld })
  end)
end)
