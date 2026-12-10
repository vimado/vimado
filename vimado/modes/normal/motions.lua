-- vimado/modes/normal/motions.lua — normal mode's motion keys (#190): every
-- vimado/document motion plus ; and , move the cursor (cmd.motion). Pure.
local normal = require("vimado.modes.normal")

local M = {}

function M.keys(cmd, shared)
  local kt = normal.motion_keys(function(name, count, arg) return cmd.motion(name, count, arg) end, shared)
  -- mod+; is the modal entry key (config.modal.key): ; gets no global
  kt[";"].global = false
  -- mod+w is the window prefix (^W, ADR 0016)
  kt.w.global = false
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272): data only
  local function row(r, doc, ...)
    for i, e in ipairs({ ... }) do
      e.row = r
      if i == 1 then e.doc = doc end
    end
  end
  local star
  for _, p in ipairs(kt.patterns) do if p[1] == "%*" then star = p end end
  row("`j` / `k`", "next / previous line; focus returns to the line's last client", kt.j, kt.k)
  row("`gg` / `G` / `{n}G`", "first / last line / line n", kt.g.g, kt.G)
  row("`h` / `l`, `0` / `$`", "previous / next client on the line, first / last client", kt.h, kt.l, kt["0"], kt["$"])
  row("`w` / `b` / `e`", "next / previous client, across lines; end of the line, then the next line's", kt.w, kt.b, kt.e)
  row("`{` / `}`", "first / last line of the paragraph (a run of lines in one ink, `t p`), then of the "
    .. "previous / next one", kt["{"], kt["}"])
  row("`f{c}` / `F{c}`, `;` / `,`",
    "next / previous client on the line whose class starts with `c`; repeat", kt.f, kt.F, kt[";"], kt[","])
  row("`*` / `#`", "next / previous client of the focused client's class, on any line", star, kt["#"])
  -- n / N share search.lua's row (/), which holds its doc
  row("`/`, `n` / `N`", nil, kt.n, kt.N)
  return kt
end

return M
