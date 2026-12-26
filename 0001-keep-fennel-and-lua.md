---
status: superseded
superseded-by: 25
---

# 1. Keep Fennel and Lua side by side; Lua is primary

Date: 2026-10-22

## Status

Superseded by [ADR 0025](0025-vimado-ai-in-lua.md) (2026-12-15)

## Context

vimado merges two AwesomeWM projects:

- **vimado** itself, the shell (bars, titlebars, wallpaper, palette, menus): about 3k lines of Lua,
  the most active of the two (45 commits in October 2026, PR-based), with a lot of AwesomeWM
  4.3 gotchas encoded in it.
- **fllowm**, the AI layer (Ollama chat, actions, context, history): about 1.2k lines of Fennel,
  compiled to Lua that is committed, with a `check-compiled` drift guard. Its two macros
  (`push!`, `with-file`) are trivial, and its specs are already Lua.

AwesomeWM loads only Lua (5.3 here), and the two codebases barely overlap. The question was
whether to port everything to Fennel up front.

## Decision

Keep both languages for now, with Lua as the primary language.

- The shell stays Lua in `vimado/`.
- vimado AI stays Fennel in `src/vimado/ai/`. It compiles to the committed `vimado/ai/*.lua`, which
  is never edited by hand; `make check` fails on drift.
- New code is Lua unless it lives in `src/vimado/ai/`.
- Any later migration goes toward Lua, not Fennel.

## Consequences

- Two toolchains (Fennel to edit the AI layer; luac5.3/luacheck/busted for everything) and one
  compile step, gated by `make check-compiled`.
- Runtime is pure Lua. Users need no Fennel.
- Contributors to `src/vimado/ai/` need Fennel 1.5.1+ (1.6.1 compiles identical output).
- **Revisit trigger:** the next substantial change to a `vimado/ai` module ports that module to
  Lua, with its spec unchanged as the safety net. Once the last module is ported, drop the
  Fennel targets and this ADR is superseded.
