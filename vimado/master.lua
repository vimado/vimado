-- vimado/master.lua — the master of a screen's tiled clients. Pure.
-- awful.client.getmaster(s) is the first *visible* client, which may be a
-- floating one; callers hand awful.client.tiled(s) here instead (#355).
local M = {}

-- the first of list (a screen's tiled clients, in mod+j order) that really
-- tiles; floating, maximized and fullscreen ones never are the master
function M.pick(list)
  for _, c in ipairs(list or {}) do
    if not (c.floating or c.maximized or c.fullscreen) then return c end
  end
  return nil
end

return M
