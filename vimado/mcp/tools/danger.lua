-- vimado/mcp/tools/danger.lua — the `danger` tier: off unless config.mcp.allow
-- names it. Closing a window can lose its unsaved work; spawn runs anything.
local compat = require("vimado.compat")
local schema = require("vimado.mcp.schema")

return {
  {
    name = "kill_window",
    description = "Close a window, like ^W c (mod+w c): the program may lose unsaved work. "
      .. "Prefer this over xdotool windowclose or wmctrl -c.",
    inputSchema = schema.object({ id = { type = "integer", minimum = 1 } }, { "id" }),
    handler = function(args)
      for _, c in ipairs(client.get()) do
        if compat.window_id(c) == args.id then
          -- read before the kill: the agent toast names what closed
          local class, pid = require("vimado.mcp.transport").clip(c.class or "", 80), c.pid
          require("vimado.freezer").close(c)  -- a frozen app can't answer the close: thaw first
          return { ok = true, result = { id = args.id, class = class, pid = pid } }
        end
      end
      return { ok = false, error = "no window with id " .. args.id }
    end,
  },
  {
    name = "spawn",
    description = "Start a program from an argv list (no shell: no pipes, globs or "
      .. "variables), like the launcher. Prefer this over a shell for GUI apps.",
    inputSchema = schema.object({ argv = { type = "array", items = { type = "string" } } }, { "argv" }),
    handler = function(args)
      if #args.argv == 0 or args.argv[1] == "" then return { ok = false, error = "argv needs a program" } end
      local argv = {}
      for i, a in ipairs(args.argv) do argv[i] = a end
      local pid = require("awful").spawn(argv, false)
      if type(pid) ~= "number" then return { ok = false, error = tostring(pid) } end
      return { ok = true, result = { pid = pid } }
    end,
  },
}
