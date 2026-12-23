# shellcheck shell=bash disable=SC2154
# spec/somewm/ex.sh — the palette's shell ex commands under somewm (#728; #709,
# #711). Sourced by clients.sh (its ev, key, spawn, focus_reader, holds, eq,
# tmp). `:!echo ok` toasts its output and exit status; `:term sleep 120` opens
# a Wayland terminal as the word after the cursor's.

focus_reader >/dev/null
# type a line into the palette's query and press Enter (wtype -> its grabber)
ex_run() {
  ev "require('vimado.cmdpalette').open() return 'ok'" >/dev/null
  sleep 0.4
  key "$1"
  key -k Return
}

ex_run '!echo ok'
holds "ex: ':!echo ok' toasts its output and exit status" \
  '(function() for _, n in ipairs(require("naughty").active) do
    if n.title == "!echo ok" and (n.message or n.text or ""):find("ok\nexit 0", 1, true) then return true end
  end return false end)()'

# a new kitty is the word the terminal ex command placed (c.window is 0 on somewm: key by pid); the reader is the cursor's
words="local ids = {} for _, c in ipairs(client.get()) do ids[c.pid] = true end"
ev "$words"' _G.vimado_ex_seen = ids return "ok"' >/dev/null
focus_reader >/dev/null
ex_run 'term sleep 120'
holds "ex: ':term' opens a terminal client" \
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
