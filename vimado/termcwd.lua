-- vimado/termcwd.lua — a new terminal opens in the focused terminal's directory
-- (#711): is the client a terminal, which process in its tree is the foreground
-- one, the argv that starts the terminal there. Pure; `vimado/spawn.lua` reads
-- /proc (runtime). The directory goes in as argv, never into a shell string.
local M = {}

-- the program of a terminal command: "kitty -o x" -> "kitty", "/usr/bin/foot" -> "foot"
local function program(cmd)
  local first = tostring(cmd or ""):match("^%s*(%S+)") or ""
  return first:match("([^/]+)$") or first
end
M.program = program

-- is client class `class` the terminal `terminal` names? Case apart ("Alacritty"
-- / alacritty); the class is the program's name for kitty, foot, alacritty.
function M.is_terminal(class, terminal)
  local p = program(terminal):lower()
  return p ~= "" and type(class) == "string" and class:lower() == p
end

-- /proc/<pid>/task/<tid>/children text -> pids, in the order given
function M.parse_children(text)
  local out = {}
  for n in (text or ""):gmatch("%d+") do out[#out + 1] = tonumber(n) end
  return out
end

-- /proc/<pid>/stat text -> { tty, tpgid } (tty_nr, the foreground process group
-- of the controlling tty), nil when unparsable. comm may hold spaces and
-- parentheses: the fields start after the last ")".
function M.parse_stat(text)
  local rest = tostring(text or ""):match("^.*%)%s+(.*)$")
  if not rest then return nil end
  -- state ppid pgrp session tty_nr tpgid
  local _, _, _, _, tty, tpgid = rest:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)")
  tty, tpgid = tonumber(tty), tonumber(tpgid)
  if not (tty and tpgid) then return nil end
  return { tty = tty, tpgid = tpgid }
end

-- the process whose directory a new terminal takes: of the terminal's children,
-- the newest one with a controlling tty (its shell; helpers such as kitty's
-- kittens have none), then that tty's foreground process group's leader, else
-- the shell. nil without a shell. read_children(pid) / read_stat(pid) -> text or nil.
function M.foreground(pid, read_children, read_stat)
  local shell
  for _, k in ipairs(M.parse_children(read_children(pid))) do
    local st = M.parse_stat(read_stat(k))
    if st and st.tty ~= 0 and (not shell or k > shell.pid) then shell = { pid = k, st = st } end
  end
  if not shell then return nil end
  local fg = shell.st.tpgid
  if fg > 0 and fg ~= shell.pid and M.parse_stat(read_stat(fg)) then return fg end
  return shell.pid
end

-- the flag that sets a known terminal's working directory
local FLAGS = {
  kitty = { "--directory" },
  foot = { "--working-directory" },
  alacritty = { "--working-directory" },
}

-- split a terminal command on whitespace (config.terminal is a command, not a shell line)
local function split(cmd)
  local out = {}
  for w in cmd:gmatch("%S+") do out[#out + 1] = w end
  return out
end

-- terminal command, dir -> argv starting it in `dir`. Known terminals take their
-- flag; any other goes through a `cd` wrapper that gets dir and the command as
-- positional parameters (nothing is interpolated).
-- `tail`: arguments after the terminal's own (`-e prog ...`), after the flag.
function M.argv(terminal, dir, tail)
  local argv = split(terminal)
  local flag = FLAGS[program(terminal):lower()]
  local out
  if flag then
    out = argv
    out[#out + 1] = flag[1]
    out[#out + 1] = dir
  else
    out = { "/bin/sh", "-c", 'cd -- "$1" && shift && exec "$@"', "vimado-termcwd", dir }
    for _, w in ipairs(argv) do out[#out + 1] = w end
  end
  for _, w in ipairs(tail or {}) do out[#out + 1] = w end
  return out
end

-- an absolute directory, else `home`
function M.dir(path, home)
  if type(path) == "string" and path:sub(1, 1) == "/" then return path end
  return home
end

return M
