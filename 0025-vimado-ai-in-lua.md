---
status: accepted
supersedes: [1]
---

# 25. vimado AI is Lua; nothing is compiled to Lua

Date: 2026-12-15

## Status

Accepted (2026-12-15, #506). Supersedes [ADR 0001](0001-keep-fennel-and-lua.md).

## Context

ADR 0001 kept vimado AI in Fennel (`src/vimado/ai/*.fnl`, compiled to committed `vimado/ai/*.lua`) and said any
migration goes toward Lua, one module at a time, with the specs as the safety net. Since then:

- vimado AI stayed the only Fennel. It cost a compiler in CI and on contributors' machines, a drift check, a lint
  exclusion and a rule never to edit files that sit in `vimado/`.
- The compiled output could not follow the pure / runtime split the rest of `vimado/` uses: the wire format and the
  system prompt sat in modules that need awesome.
- It re-implemented things vimado has: a colour parser, two markup escapers, a second copy of the prompt loop.
- The LuaJIT floor (ADR 0024) applies to every Lua file, generated or not.

## Options

**A. Port module by module**, as 0001 planned. Small steps, but the toolchain stays until the last one.

**B. Port everything at once**, then drop the toolchain. One larger change, checked by the existing specs.

## Decision

B. vimado is Lua only: no source language that compiles to Lua.

- `src/`, the macros and the make targets `compile-fennel`, `check-compiled` and `gen-spec` are gone.
- `vimado/ai/` follows the same split as `vimado/`. Pure: `config`, `wire`, `sysprompt`, `actionrules`, `history` (file IO
  only), `inks`, `spec`. Runtime: `init`, `ollama`, `context`, `actions`, `prompt`, `widget`, `prompt_widget`,
  `wibar_pill`.
- `vimado/ai/spec.lua`, the API reference the model reads, is edited by hand. Its generator only wrapped a Markdown
  file in a long string.
- Files generated from data (`vimado/tokens.lua`, `kitty/`, `gtk/`, `qt/`, the key tables) are not affected.

## Consequences

- One toolchain: `luac5.3`, luacheck and busted cover `vimado/ai/` like any other module.
- The pure parts of vimado AI have specs that need no awesome mock.
- `vimado/ai/` runs on LuaJIT without a version branch.
- fllowm's Fennel can no longer be copied in; a fix made there has to be ported.
