-- vimado/mcp/server.lua — the MCP Unix socket, served by Gio on awesome's GLib
-- main loop. Reads and writes are async: a client that stalls (or stops
-- reading) can't block the WM. Dir 0700, socket 0600, peer uid checked.
-- Runtime module: lgi only, nothing built at require time.
local transport = require("vimado.mcp.transport")

local M = {}

M.MAX_CONNS = 4
local CHUNK = 64 * 1024

-- agents: sessions past the MCP handshake, for the wibar cell
-- (vimado::mcp_agents carries changes); a health check that connects and
-- leaves isn't one. `open` counts raw connections, for the cap.
local count, open = 0, 0
function M.agents() return count end

-- keep Gio objects referenced, or the GC closes them under us
local live = { service = nil, conns = {} } -- luacheck: ignore 241

-- the socket file's owner: us, since we just created it
local function own_uid(Gio, path)
  local info = Gio.File.new_for_path(path):query_info("unix::uid", Gio.FileQueryInfoFlags.NONE)
  return info and info:get_attribute_uint32("unix::uid")
end

local function serve(Gio, GLib, conn, opts, on_ready, on_close)
  local input, output = conn:get_input_stream(), conn:get_output_stream()
  local framer = transport.framer()
  local queue, writing, closed = {}, false, false

  local function close()
    if closed then return end
    closed = true
    conn:close()
    on_close()
  end

  local function pump()
    if writing or closed or #queue == 0 then return end
    writing = true
    local data = table.remove(queue, 1)
    output:write_bytes_async(GLib.Bytes(data), GLib.PRIORITY_DEFAULT, nil, function(src, res)
      writing = false
      local n = src:write_bytes_finish(res)
      if not n or n < 0 then return close() end
      if n < #data then table.insert(queue, 1, data:sub(n + 1)) end
      pump()
    end)
  end

  local function send(s)
    if closed then return end
    queue[#queue + 1] = s .. "\n"
    pump()
  end

  local session = opts.session(on_ready)
  local function read()
    input:read_bytes_async(CHUNK, GLib.PRIORITY_DEFAULT, nil, function(src, res)
      if closed then return end
      local bytes = src:read_bytes_finish(res)
      if not bytes or bytes:get_size() == 0 then return close() end
      local lines, err = framer:feed(bytes.data)
      if not lines then
        opts.log("closed a connection: " .. err)
        return close()
      end
      for _, line in ipairs(lines) do
        local ok, perr = pcall(session.handle, session, line, send)
        if not ok then opts.log("protocol error: " .. tostring(perr)) end
      end
      read()
    end)
  end
  read()
end

-- opts.path: socket path; opts.session(on_ready): a new vimado.mcp.protocol session;
-- opts.log(line). Returns true, or nil and an error.
function M.start(opts)
  local lgi = require("lgi")
  local Gio, GLib = lgi.Gio, lgi.GLib
  local dir = opts.path:match("^(.*)/[^/]+$")
  if GLib.mkdir_with_parents(dir, tonumber("700", 8)) ~= 0 or GLib.chmod(dir, tonumber("700", 8)) ~= 0 then
    return nil, "can't create " .. dir
  end
  os.remove(opts.path)  -- a stale socket from a crash or restart

  local service = Gio.SocketService()
  local ok, err = service:add_address(Gio.UnixSocketAddress.new(opts.path),
    Gio.SocketType.STREAM, Gio.SocketProtocol.DEFAULT)
  if not ok then return nil, tostring(err) end
  GLib.chmod(opts.path, tonumber("600", 8))
  local uid = own_uid(Gio, opts.path)
  if not uid then return nil, "can't stat " .. opts.path end

  service.on_incoming = function(_, conn)
    local cred = conn:get_socket():get_credentials()
    if not cred or cred:get_unix_user() ~= uid then
      opts.log("refused a peer with another uid")
      conn:close()
      return true
    end
    if open >= M.MAX_CONNS then
      opts.log("refused a connection: already " .. M.MAX_CONNS)
      conn:close()
      return true
    end
    open = open + 1
    live.conns[conn] = true
    local ready = false
    serve(Gio, GLib, conn, opts, function()
      ready = true
      count = count + 1
      opts.log("agent connected")
      awesome.emit_signal("vimado::mcp_agents", count)
    end, function()
      open = open - 1
      live.conns[conn] = nil
      if ready then
        count = count - 1
        opts.log("agent disconnected")
        awesome.emit_signal("vimado::mcp_agents", count)
      end
    end)
    return true
  end
  service:start()
  live.service = service

  awesome.connect_signal("exit", function()
    service:stop()
    os.remove(opts.path)
  end)
  return true
end

return M
