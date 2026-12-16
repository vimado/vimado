-- vimado/measure.lua — a widget tree's size where wibox.widget.base.fit_widget is
-- gone (somewm, #390): Clay lays the tree out in C only once the drawin has a
-- size, so vimado sizes its popups from this walk instead. Stock widgets only:
-- forced sizes, textbox text, imagebox image, margins, fixed / align stacking
-- along their dir; any other stock widget is as big as its biggest child.
-- vimado's own widgets answer their own :fit (Clay leaves them out for now,
-- #395); one that wraps a child fits it through compat.fit, so back here.
-- Pure: widgets are only read, the text size comes from compat.
local compat = require("vimado.compat")

-- "textbox" for wibox.widget.textbox; somewm may prefix its install path
local function kind(w)
  return (rawget(w, "widget_name") or ""):match("wibox%.%a+%.([%w_]+)$")
end

local function measure(ctx, w, width, height)
  local p = w._private or {}
  if p.visible == false then return 0, 0 end
  local k, cw, ch = kind(w), 0, 0
  local kids = w.get_children and w:get_children() or {}
  if k == "textbox" then
    cw, ch = compat.preferred_size(w, ctx.screen)
  elseif k == "imagebox" or (not k and p.default and p.default.width) then
    -- (a vimado.draw canvas is an imagebox under its own widget_name, #499)
    cw, ch = p.default and p.default.width or 0, p.default and p.default.height or 0
  elseif k == "margin" then
    local dw, dh = (p.left or 0) + (p.right or 0), (p.top or 0) + (p.bottom or 0)
    if kids[1] then
      cw, ch = measure(ctx, kids[1], math.max(width - dw, 0), math.max(height - dh, 0))
    end
    cw, ch = cw + dw, ch + dh
  elseif not k and w.fit then
    cw, ch = w:fit(ctx, width, height)
  elseif p.dir == "x" or p.dir == "y" then
    local y = p.dir == "y"
    local gap = k == "align" and 0 or (p.spacing or 0)
    for i, c in ipairs(kids) do
      local a, b = measure(ctx, c, y and width or math.max(width - cw, 0),
        y and math.max(height - ch, 0) or height)
      local sep = i > 1 and gap or 0
      if y then cw, ch = math.max(cw, a), ch + b + sep
      else cw, ch = cw + a + sep, math.max(ch, b) end
    end
  else
    for _, c in ipairs(kids) do
      local a, b = measure(ctx, c, width, height)
      cw, ch = math.max(cw, a), math.max(ch, b)
    end
  end
  -- Clay takes a text's forced_height as a floor and grows it to the lines
  -- (a keycap's 12px over a 16px line, #499); every other widget keeps it
  cw = p.forced_width or cw
  ch = k == "textbox" and p.forced_height and math.max(p.forced_height, ch) or p.forced_height or ch
  return math.max(math.min(cw, width), 0), math.max(math.min(ch, height), 0)
end

return measure
