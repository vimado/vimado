-- bin/syntax-luajit.lua — parse Lua files with LuaJIT and list every line it refuses.
-- Usage: luajit bin/syntax-luajit.lua <file>... (make syntax-luajit)
-- A parser stops at its first error: each `//` is swapped for `/` in memory and the file
-- parsed again, so one run lists them all.
if not rawget(_G, "jit") then
  io.stderr:write("syntax-luajit: run me with luajit, not ", _VERSION, "\n")
  os.exit(2)
end

-- the refused lines of a source, as { line, message, text }
local function blockers(src)
  local lines, out, seen = {}, {}, {}
  for l in (src .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
  local orig = { unpack(lines) }
  while true do
    local ok, err = loadstring(table.concat(lines, "\n"), "=src")
    if ok then return out end
    local n, msg = err:match("^src:(%d+): (.*)$")
    n = tonumber(n)
    if not n then out[#out + 1] = { 0, err, "" } return out end
    local fixed, count = lines[n]:gsub("//", "/", 1)
    local floordiv = count == 1 and msg:find("near '/'", 1, true)
    if not seen[n] then
      seen[n] = true
      out[#out + 1] = { n, floordiv and "floor division" or msg, orig[n]:match("^%s*(.-)%s*$") }
    end
    if not floordiv then return out end
    lines[n] = fixed
  end
end

if #arg == 0 then
  io.stderr:write("syntax-luajit: no Lua files given\n")
  os.exit(2)
end

local bad, total = 0, 0
for _, path in ipairs(arg) do
  local f = assert(io.open(path, "rb"))
  local found = blockers((f:read("*a"):gsub("^#[^\n]*", "")))
  f:close()
  if #found > 0 then bad = bad + 1 end
  total = total + #found
  for _, b in ipairs(found) do print(("%s:%d: %s: %s"):format(path, b[1], b[2], b[3])) end
end

if total > 0 then
  print(("syntax-luajit: %d lines in %d of %d files do not parse (%s)"):format(total, bad, #arg, jit.version))
  os.exit(1)
end
print(("syntax-luajit: %d files ok (%s)"):format(#arg, jit.version))
