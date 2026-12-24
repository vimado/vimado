# shellcheck shell=bash disable=SC2154
# spec/somewm/ex.sh — the palette's shell ex commands under somewm (#728; #709,
# #711). Sourced by clients.sh (its ev, key, spawn, focus_reader, holds, eq,
# tmp, wait_for). `:!echo ok` toasts its output and exit status; `:term sleep 120`
# opens a Wayland terminal as the word after the cursor's.

focus_reader >/dev/null

# the palette's query as vimado.cmdpalette holds it: state is a module local,
# reached through M.render's upvalue (eval takes one line)
palette_query() {
  ev '(function()
local M = require("vimado.cmdpalette")
for i = 1, 60 do
  local n, v = debug.getupvalue(M.render, i)
  if not n then break end
  if n == "state" then return v and v.query or "" end
end
return ""
end)()'
}

# the active toasts' titles and messages: a failing ex check then says whether
# no command ran or its toast had other text (#803)
toasts() {
  ev 'local t = {} for _, n in ipairs(require("naughty").active) do
    t[#t + 1] = (n.title or "?") .. ": " .. (n.message or n.text or ""):gsub("\n", " ") end
    return table.concat(t, " || ")'
}

# type a line into the palette's query and press Enter (wtype -> its grabber).
# A fixed sleep flaked under load (#803): wait for the grabber to hold the
# keyboard, then for the query to echo what wtype sent, before Return (each
# wtype is a virtual keyboard of its own, so their events may reorder)
ex_run() {
  ev "require('vimado.cmdpalette').open() return 'ok'" >/dev/null
  if ! wait_for 'keygrabber.isrunning()'; then
    echo "ex: the palette's keygrabber never ran; toasts: $(toasts)"
  fi
  key "$1"
  if ! wait_for "(function()
local M = require('vimado.cmdpalette')
for i = 1, 60 do
  local n, v = debug.getupvalue(M.render, i)
  if not n then break end
  if n == 'state' then return v and v.query == '$1' end
end
return false end)()"; then
    echo "ex: the query never echoed '$1', holds '$(palette_query)'; toasts: $(toasts)"
  fi
  key -k Return
}

# holds, and on failure names the active toasts: the next flake says what the
# palette ran (#803)
ex_holds() {
  local r=no
  wait_for "$2" && r=yes
  [[ $r == yes ]] || echo "ex: active toasts: $(toasts)"
  eq "$1" "$r" yes
}

ex_run '!echo ok'
ex_holds "ex: ':!echo ok' toasts its output and exit status" \
  '(function() for _, n in ipairs(require("naughty").active) do
    if n.title == "!echo ok" and (n.message or n.text or ""):find("ok\nexit 0", 1, true) then return true end
  end return false end)()'

# a new kitty is the word the terminal ex command placed (c.window is 0 on somewm: key by pid); the reader is the cursor's
words="local ids = {} for _, c in ipairs(client.get()) do ids[c.pid] = true end"
ev "$words"' _G.vimado_ex_seen = ids return "ok"' >/dev/null
focus_reader >/dev/null
ex_run 'term sleep 120'
ex_holds "ex: ':term' opens a terminal client" \
  '(function() for _, c in ipairs(client.get()) do
    if c.class == "kitty" and not vimado_ex_seen[c.pid] then vimado_ex_new = c return true end
  end return false end)()'
sleep 0.5
eq "ex: the terminal is the word after the cursor's" \
  "$(ev 'local r, n = vimado_ex_new, nil
for _, c in ipairs(r:tags()[1]:clients()) do if c.class == "reader" then n = c end end
local cs = r:tags()[1]:clients()
for i, c in ipairs(cs) do if c == n then return tostring(cs[i + 1] == r) end end return "no reader"')" true
ev "vimado_ex_new:kill() return 'ok'" >/dev/null
