-- vimado/dmenusrv.lua — the dmenu socket (#249): bin/vimado-dmenu sends rows,
-- the palette's pick list shows them, the pick goes back as one line. One
-- socket per display (not awesome-client: that reaches whichever awesome owns
-- the session bus). Reads are async on awesome's GLib loop, so a 30k-line
-- stdin never blocks the WM. Dir 0700, socket 0600, peer uid checked.
-- Runtime module: lgi only, nothing built at require time.
local dmenu = require("vimado.dmenu")
local T = require("vimado.skin").t

local M = {}

local CHUNK = 64 * 1024
-- requests in flight (reading or showing): each may buffer MAX_INPUT
M.MAX_CONNS = 4

-- keep Gio objects referenced, or the GC closes them under us
local live = { service = nil, conns = {} } -- luacheck: ignore 241
-- every read and write takes it: cancelled on "exit", so the callbacks
-- complete in somewm's drain instead of outliving its Lua state (#426)
local cancel

local function log(msg) io.stderr:write("vimado: dmenu: " .. msg .. "\n") end

local function own_uid(Gio, path)
  local info = Gio.File.new_for_path(path):query_info("unix::uid", Gio.FileQueryInfoFlags.NONE)
  return info and info:get_attribute_uint32("unix::uid")
end

-- write the reply, then close; a client that went away just loses it
local function answer(GLib, conn, line)
  if live.conns[conn] == nil then return end
  live.conns[conn] = nil
  conn:get_output_stream():write_bytes_async(GLib.Bytes(line), GLib.PRIORITY_DEFAULT, cancel, function(src, res)
    pcall(src.write_bytes_finish, src, res)
    conn:close()
  end)
end

local function show(GLib, conn, req)
  local cmdpalette = require("vimado.cmdpalette")
  -- opening hides the palette before: a request it held answers cancel
  cmdpalette.open{ rows = req.rows, source = "dmenu", title = req.prompt or "dmenu", placeholder = req.prompt,
    lines = req.lines, free = true, note = T("dmenu_note"),
    on_pick = function(row, query, alt)
      answer(GLib, conn, dmenu.reply_ok(dmenu.pick_text(row, query, alt)))
    end,
    on_cancel = function()
      answer(GLib, conn, dmenu.REPLY_CANCEL)
    end }
end

local function serve(GLib, conn)
  local input, parts, size = conn:get_input_stream(), {}, 0
  live.conns[conn] = true
  local function read()
    input:read_bytes_async(CHUNK, GLib.PRIORITY_DEFAULT, cancel, function(src, res)
      local ok, bytes = pcall(src.read_bytes_finish, src, res)
      if not ok or not bytes then live.conns[conn] = nil; return conn:close() end
      local n = bytes:get_size()
      if n > 0 then
        size = size + n
        if size > dmenu.MAX_INPUT then
          return answer(GLib, conn, dmenu.reply_error(("input over %d bytes"):format(dmenu.MAX_INPUT)))
        end
        parts[#parts + 1] = bytes.data
        return read()
      end
      -- EOF: nothing sent is vimado-dmenu's liveness probe
      if size == 0 then live.conns[conn] = nil; return conn:close() end
      local req, err = dmenu.parse(table.concat(parts))
      parts = nil
      if not req then
        log("refused a request: " .. err)
        return answer(GLib, conn, dmenu.reply_error(err))
      end
      show(GLib, conn, req)
    end)
  end
  read()
end

-- Returns true, or nil and an error.
function M.start()
  local lgi = require("lgi")
  local Gio, GLib = lgi.Gio, lgi.GLib
  local path, perr = dmenu.socket_path(os.getenv)
  if not path then return nil, perr end
  local dir = path:match("^(.*)/[^/]+$")
  if GLib.mkdir_with_parents(dir, tonumber("700", 8)) ~= 0 or GLib.chmod(dir, tonumber("700", 8)) ~= 0 then
    return nil, "can't create " .. dir
  end
  os.remove(path)  -- a stale socket from a crash or restart

  cancel = Gio.Cancellable()
  local service = Gio.SocketService()
  local ok, err = service:add_address(Gio.UnixSocketAddress.new(path),
    Gio.SocketType.STREAM, Gio.SocketProtocol.DEFAULT)
  if not ok then return nil, tostring(err) end
  GLib.chmod(path, tonumber("600", 8))
  local uid = own_uid(Gio, path)
  if not uid then return nil, "can't stat " .. path end

  service.on_incoming = function(_, conn)
    local cred = conn:get_socket():get_credentials()
    if not cred or cred:get_unix_user() ~= uid then
      log("refused a peer with another uid")
      conn:close()
      return true
    end
    local open = 0
    for _ in pairs(live.conns) do open = open + 1 end
    if open >= M.MAX_CONNS then
      log("refused a connection: already " .. M.MAX_CONNS)
      conn:close()
      return true
    end
    serve(GLib, conn)
    return true
  end
  service:start()
  live.service = service

  awesome.connect_signal("exit", function()
    cancel:cancel()
    service:stop()
    service:close()
    os.remove(path)
  end)
  return true
end

return M
