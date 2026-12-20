local pictograms = require("vimado.pictograms")

-- the layout names the design system's LayoutSwitcher lists, as awesome names
local SPEC = { "scroll", "tile", "tileleft", "tilebottom", "fairv", "fairh", "spiral",
               "dwindle", "max", "fullscreen", "floating" }

describe("vimado.pictograms", function()
  it("draws every spec layout", function()
    for _, name in ipairs(SPEC) do
      assert.is_table(pictograms.shapes[name], name)
      assert.is_true(#pictograms.shapes[name] > 0, name)
    end
  end)

  it("keeps every shape inside the 28 box", function()
    for name, ops in pairs(pictograms.shapes) do
      for _, op in ipairs(ops) do
        if op[1] == "rect" then
          assert.is_true(op[2] >= 0 and op[3] >= 0, name)
          assert.is_true(op[2] + op[4] <= pictograms.size and op[3] + op[5] <= pictograms.size, name)
        else
          assert.is_true(#op % 2 == 1, name)
          for i = 2, #op do assert.is_true(op[i] >= 0 and op[i] <= pictograms.size, name) end
        end
      end
    end
  end)

  -- the design's grid: cells inside a 2-unit margin, at least a 2-unit gap
  -- between any two cells (floating overlaps on purpose; fullscreen is one rect)
  it("keeps tiled layouts on the design grid", function()
    for name, ops in pairs(pictograms.shapes) do
      if name ~= "floating" then
        local rects = {}
        for _, op in ipairs(ops) do if op[1] == "rect" then rects[#rects + 1] = op end end
        for i, a in ipairs(rects) do
          assert.is_true(a[2] >= 2 and a[3] >= 2 and a[2] + a[4] <= 26 and a[3] + a[5] <= 26, name)
          for j = i + 1, #rects do
            local b = rects[j]
            local gx = math.max(b[2] - (a[2] + a[4]), a[2] - (b[2] + b[4]))
            local gy = math.max(b[3] - (a[3] + a[5]), a[3] - (b[3] + b[5]))
            assert.is_true(math.max(gx, gy) >= 2, name .. " cells " .. i .. "," .. j)
          end
        end
      end
    end
  end)

  -- awesome's own geometry: fairh at 3 clients, spiral and dwindle at 5
  -- (at 4 they are the same partition)
  it("draws fairh, spiral and dwindle as awesome lays them out", function()
    assert.same({ { "rect", 2, 2, 11, 11 }, { "rect", 15, 2, 11, 11 }, { "rect", 2, 15, 24, 11 } },
      pictograms.shapes.fairh)
    assert.same({ { "rect", 2, 2, 11, 24 }, { "rect", 15, 2, 11, 11 }, { "rect", 22, 15, 4, 11 },
                  { "rect", 15, 21, 5, 5 }, { "rect", 15, 15, 5, 4 } },
      pictograms.shapes.spiral)
    assert.same({ { "rect", 2, 2, 11, 24 }, { "rect", 15, 2, 11, 11 }, { "rect", 15, 15, 4, 11 },
                  { "rect", 21, 15, 5, 4 }, { "rect", 21, 21, 5, 5 } },
      pictograms.shapes.dwindle)
  end)

  it("draws scroll as the design's: a whole column between two cut ones", function()
    assert.same({ { "rect", 8, 2, 12, 24 }, { "poly", 1, 2, 6, 2, 6, 26, 1, 26 },
                  { "poly", 27, 2, 22, 2, 22, 26, 27, 26 } }, pictograms.shapes.scroll)
  end)

  it("draws bsp as a tree: both halves split, then the bottom right", function()
    assert.same({ { "rect", 2, 2, 11, 11 }, { "rect", 2, 15, 11, 11 }, { "rect", 15, 2, 11, 11 },
                  { "rect", 15, 15, 5, 11 }, { "rect", 22, 15, 4, 11 } },
      pictograms.shapes.bsp)
  end)

  -- stroked, never filled: draw order is invisible, so compare the drawn sets
  it("draws no two layouts alike", function()
    local function key(ops)
      local s = {}
      for _, op in ipairs(ops) do s[#s + 1] = table.concat(op, ",") end
      table.sort(s)
      return table.concat(s, ";")
    end
    local seen = {}
    for name, ops in pairs(pictograms.shapes) do
      local k = key(ops)
      assert.is_nil(seen[k], name .. " looks like " .. tostring(seen[k]))
      seen[k] = name
    end
  end)

  it("labels fairv as the config name fair", function()
    assert.equal("fair", pictograms.label("fairv"))
    assert.equal("tile", pictograms.label("tile"))
  end)
end)
