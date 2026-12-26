---
status: accepted
---

# 24. The Lua floor is LuaJIT 2.1: 5.1 syntax plus vimado.luacompat

Date: 2026-12-14

## Status

Accepted (2026-12-14, #450). Epic #449 carries it out; until it lands vimado still needs Lua 5.3.

## Context

vimado was written for Lua 5.3, the version Arch builds awesome 4.3 with. Other builds it could run on are LuaJIT:
`awesome-luajit`, and somewm, whose meson autodetect prefers LuaJIT. A user hit the parse error there (#447), and
`vimado-somewm` has refused such a build since #448.

Measured on 2026-12-14 at b1d8104, with LuaJIT 2.1.1795877850 (Arch, built without LUA52COMPAT):

- `//` does not parse: 17 lines in 8 of the 196 shipped files, `vimado/lines.lua` on setup's require chain among them.
- 72 uses of what LuaJIT lacks, in 32 files: `table.unpack` (29), `utf8` (22), `math.tointeger` (12),
  `math.type` (5), `table.pack` (4).
- vimado AI takes a `_VERSION == "Lua 5.1"` branch that loads a chunk without its environment.
- The default `package.path` has no `./?/init.lua`, so `require("vimado")` fails (#453).
- Nothing else shows in the unit specs: a throwaway copy with `//` rewritten and those functions shimmed passes
  2148 of 2149, and the one failure is the vimado AI branch.

LuaJIT already has `goto`, `\u{}` escapes, `table.move`, `load` with a mode and an environment, and `xpcall` with
arguments.

## Options

**A. Stay on Lua 5.3** and refuse LuaJIT builds. No work, but vimado stays off builds users have.

**B. One source tree on the common subset**, with the missing functions in one module.

**C. Translate the sources for LuaJIT at install time.** The shipped code is then not the code that was tested or
that a traceback names, and every install needs the build step.

## Decision

Option B. The floor is LuaJIT 2.1 without LUA52COMPAT: Lua 5.1 syntax plus LuaJIT's own extensions, and
`vimado.luacompat` for the rest. Lua 5.3 stays supported, so shipped code must run on both.

Rules for new code in `vimado/`, `rc.lua`, `theme.lua`, `config.example.lua` and the Lua compiled from `src/vimado/ai/`:

- No syntax newer than LuaJIT's: no `//`, no bitwise operators, no `<const>` / `<close>`. Floor division is
  `math.floor(a / b)`.
- `unpack`, `pack`, `utf8.*`, `math.type` and `math.tointeger` come from `vimado.luacompat`, never from the globals.
  It is the only module that probes for them, and it adds nothing to the global tables: awesome and the user's
  config share those.
- Probe for a feature, never compare `_VERSION`: LuaJIT says "Lua 5.1" and has more than 5.1 does.
- Do not rely on the integer / float split. LuaJIT has one number type: `tostring(4 / 2)` is `2` there and `2.0`
  on 5.3. Use `%d` or `math.floor` before a number becomes text.
- Do not rely on LUA52COMPAT behaviour: `__len`, `__pairs` and `__gc` on tables do nothing on Arch's LuaJIT.

`make check-luajit` enforces it: `syntax-luajit` parses with LuaJIT, `lint-luajit` runs luacheck with its `luajit` std
and fails on any undefined global or field, `test-luajit` runs the busted specs under LuaJIT.

## Consequences

- The three targets fail, and list what is left, until #451, #452 and #453 land. Then they join `make check`,
  which makes `luajit` and busted for Lua 5.1 (Arch `lua51-busted`) development dependencies, in CI too.
- `make syntax` (5.3) stays in the gate: each parser rejects what the other allows.
- The gate does not prove the runtime modules: busted loads the pure ones, and it finds `?/init.lua` itself, so
  it cannot see the `package.path` blocker. awesome-luajit (#454) and somewm on LuaJIT (#455) cover that.
- LuaJIT's unit run hides lgi. The real one reaches Gdk, which exits the process when there is no display.
- Cost: `math.floor(a / b)` reads worse than `a // b`, and a forgotten `math.floor` shows only on 5.3, as `2.0`.
