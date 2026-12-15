-- vimado/capscache.lua — memo for ui.set_caps (#523): a text's measured width by
-- (font, dpi, spacing, markup), plus the key a textbox last got, so an unchanged
-- set skips the Pango pass and the widget update. Pure.
local M = {}

-- Labels come from a small set (classes, layouts, prop words); the clock's
-- minute ticks would grow it for ever, so a full table is dropped whole (a
-- refill costs one measure per live label).
M.MAX = 256

function M.key(font, dpi, spacing, markup)
  return table.concat({ font or "", tostring(dpi or 0), tostring(spacing or 0), markup }, "\0")
end

function M.new(max)
  local self = { max = max or M.MAX, n = 0, t = {} }

  function self.get(key) return self.t[key] end

  function self.put(key, w)
    if self.t[key] == nil then
      if self.n >= self.max then self.t, self.n = {}, 0 end
      self.n = self.n + 1
    end
    self.t[key] = w
  end

  return self
end

return M
