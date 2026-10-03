# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

This is a plugin for AwesomeWM.

Read the AwesomeWM doc in /usr/share/doc/awesome

Always check which version of lua is using the current awesome environment when installing packages with `awesome --version`. Usually is 5.3, but it may differ for `awesome-luajit`.

## Project Structure

| File | Responsibility |
|---|---|
| `src/fllowm/` | Fennel source files (`.fnl`) — the source of truth for all compiled modules |
| `fllowm/actions.lua` | Registry of 12 predefined actions; `find(name)`, `descriptions()` |
| `fllowm/config.lua` | Defaults, `merge(user_cfg)`, `validate(cfg)` |
| `fllowm/context.lua` | `snapshot_state()`, `build_system_prompt()`, `build_messages()` |
| `fllowm/history.lua` | Persistent JSON chat log: `load`, `save`, `append`, `trim`, `archive` |
| `fllowm/init.lua` | `setup(cfg)` entry point — wires all modules, registers keybinding |
| `fllowm/macros.lua` | Compiled shared macros: `push!`, `with-file` |
| `fllowm/ollama.lua` | `build_request()`, `parse_response()`, `send()` via `awful.spawn.easy_async` |
| `fllowm/prompt_widget.lua` | `awful.prompt`-based wibox textbox |
| `fllowm/spec.lua` | Embedded AwesomeWM API mini-spec string (generated from `spec/awesome-api.md`) |
| `fllowm/theme.lua` | Nahui OS design system: dark/light palettes |
| `fllowm/widget.lua` | Full floating wibox chat panel: `show/hide/toggle/add_message/...` |

## Fennel Source

Fennel (`.fnl`) files are the source of truth and live in `src/fllowm/`. The compiled Lua output in `fllowm/` is checked into git. End users never need Fennel installed. All 11 modules (`actions`, `config`, `context`, `history`, `init`, `macros`, `ollama`, `prompt_widget`, `theme`, `widget`, plus `spec` auto-generated) are written in Fennel.

- **Never edit `.lua` files directly.** Always edit the `.fnl` source and recompile. This applies to `src/fllowm/*.fnl`, `examples/rc.fnl`, and any other `.fnl` file in the repo. The compiled `.lua` output is regenerated via `make compile-fennel`.
- `fllowm/spec.lua` is the only `fllowm/*.lua` with no `.fnl` counterpart — it is auto-generated via `make gen-spec`.
- Compiled Lua output will look structurally different from hand-written Lua (Fennel emits `do...end` wrappers and `_0_` temporaries). This is expected — do not reformat it.
- Set `FENNEL=/path/to/fennel` if the binary is not on your PATH.
- `compile-fennel` and `check-compiled` pass `--add-macro-path src/?.fnl` so `import-macros` resolves correctly.

## Macros

Shared macros live in `src/fllowm/macros.fnl`. Import them at the top of any `.fnl` file that needs them:

```fennel
(import-macros {: push!} :fllowm.macros)
(import-macros {: push! : with-file} :fllowm.macros)
```

Current macros:

| Macro | Expands from | Use when |
|---|---|---|
| `(push! t val)` | `(tset t (+ (# t) 1) val)` | Appending to a sequential table (`t` must be a variable, not an expression) |
| `(with-file [f err path mode] on-fail & body)` | `(let [(f err) (io.open ...)] ...)` | Opening a file with nil-guard and automatic close |

When adding new code:
- Use `push!` instead of the raw `tset` append idiom.
- Use `with-file` instead of inline `io.open` guard blocks.
- Prefer `icollect`/`fcollect`/`collect` over manual collector loops when there are no pre-initialized elements or mixed side effects.
- If a new pattern appears 3+ times across files, add a macro to `macros.fnl` rather than repeating it.

## Common Make Targets

| Target | Purpose |
|---|---|
| `make test-unit` | Unit tests, no X required |
| `make test-integration` | Smoke tests via Xvfb + awesome-client |
| `make test-integration-prompt` | Integration test for prompt widget via Xvfb |
| `make test-integration-real` | Integration test with real Ollama connection via Xvfb |
| `make test` | Both |
| `make gen-spec` | Regenerate `fllowm/spec.lua` from `spec/awesome-api.md` |
| `make install` | Compiles Fennel, generates spec, then runs `luarocks make fllowm-scm-1.rockspec` |
| `make demo-xephyr` | Run demo in Xephyr window on `:1` |
| `make demo-xpra` | Run demo under xpra on `:2000` |
| `make demo-stop` | Kill Xephyr/xpra demo processes |
| `make dev` | Compile Fennel then launch `demo-xpra` with log at `./awesome-dev.log`; override with `OLLAMA_HOST`, `OLLAMA_PORT`, `OLLAMA_MODEL` |
| `make watch` | Watch `src/fllowm/` for `.fnl` changes, recompile and hot-reload via `awesome-client` |
| `make compile-fennel` | Compile all `src/fllowm/*.fnl` → `fllowm/*.lua` |
| `make check-compiled` | CI drift guard: fail if compiled output doesn't match `.fnl` sources |
| `make test-fennel-ls` | Run Fennel LSP server tests (requires `lua5.4`) |

Ollama connection vars (default values shown) apply to `demo-xephyr`, `demo-xpra`, and `dev`. Override defaults by editing `.make.env` in the repo root:

```bash
# .make.env
OLLAMA_HOST=ollama.local
OLLAMA_PORT=11435
OLLAMA_MODEL=qwen36
LLM_API=openai
```

Or override inline:

```bash
OLLAMA_HOST=127.0.0.1 OLLAMA_PORT=11434 OLLAMA_MODEL=qwen2.5:3b make dev
```

Run a single test file directly:

```bash
lua5.3 run_tests.lua tests/unit/config_spec.lua --output=TAP
```

## Running Tests

- Test runner: `busted` via `run_tests.lua` (sets up Lua 5.3 package path)
- Mocks: `tests/helpers/awesome_mock.lua` — sets up all AwesomeWM globals
- `awful.spawn` mock is a callable table (has `__call` metamethod + `easy_async` field)

## Key Design Notes

- `fllowm/context.lua` requires `gears` — available in AwesomeWM but not in plain Lua 5.3. The mock registers it via `package.preload`.
- `send()` in `ollama.lua` defers `require("awful")` to call-time so the module loads cleanly in unit tests.
- History is written atomically (temp file + rename).
- `build_messages()` must be called **before** appending the current user message to `hist` — otherwise the message appears twice in the Ollama request.
- The rockspec declares `dkjson >= 2.5` as a dependency (the spec originally said "bundled parser" but LuaRocks dependency is equivalent and simpler).

## Integration Tests

Located in `tests/integration/`. Require Xvfb and `awesome-client`. Uses `tests/integration/mock_ollama.py` (Python 3 HTTP server on port 19999) to stub Ollama responses. These are smoke tests only — they verify fllowm loads inside a live AwesomeWM instance.

Live testing by agents uses Xephyr `:1`, not `make dev`/xpra: `.claude/skills/fllowm-dev-repl/scripts/xephyr-dev.sh` (start/stop/status/llm-check), `repl.sh` (helpers), `suite.sh [MODEL]` (live action suite). See the `fllowm-dev-repl` and `fllowm-test-loop` skills.

## Spec Generation

`fllowm/spec.lua` is auto-generated — do not edit it directly. Edit `spec/awesome-api.md` and run `make gen-spec`. The file is a Lua module returning a raw string (long bracket syntax) containing the API spec.

## lua_modules/

The `lua_modules/` directory contains LuaRocks-installed dependencies (dkjson for both Lua 5.3 and 5.4). It is not in `.gitignore` but should generally not be edited directly.

## Fennel Language Server

The repo includes a minimal LSP server (`fennel-ls.fnl`) for in-editor Fennel compilation diagnostics. It reads JSON-RPC over stdin/stdout and provides compile-time error diagnostics via `textDocument/publishDiagnostics`.

- **`fennel-ls.fnl`** — Standalone LSP server that compiles Fennel strings and reports errors as diagnostics
- **`opencode.json`** — Configures the `fennel-ls` LSP in opencode, using `fennel` with the correct Lua 5.5 package path for AwesomeWM

The LSP server requires `dkjson` (already bundled with this project) and the `fennel` module. It syncs diagnostics on file open and change, and shuts down cleanly on `:shutdown`/`:exit` requests.

<!-- graft:start -->
## Graft — repo context graph

This repo is indexed in `graft/`: small linked markdown nodes that explain each
system and carry exact file:line spans, kept in sync with the code through git.

For ANY task here — understanding how something works, finding where code lives,
or scoping a change — get context from the graph before grepping or opening
source files. Re-ask freely (it's cheap) and reuse literal identifiers you
already have (symbol, error string, file name) as the query. New to this repo?
Run `graft map` first — a token-budgeted orientation (dir clusters, hubs,
hotspots), no LLM, no key.

- Run `graft ask "<your question>" --source` → ranked nodes with the relevant
  code spans inlined (each hit's ≤8-line crux by default; `--full` for whole
  definitions when the crux isn't enough). Match the tool to the task shape:
  for understanding or editing, the top node IS the answer — cite its
  `covers:` file:line spans and edit straight from `--source`. For
  exhaustive tasks ("every occurrence / every caller of this pattern"), ranked
  results are top-N, not complete — run `graft grep "<literal>"` instead
  (exhaustive over indexed files, grouped by enclosing symbol), falling back
  to raw `grep -rn` only for unindexed files.
- `graft skeleton <file>` → every definition's signature + span, ~10× cheaper
  than reading the file; use it to skim an API surface.
- `graft callers <symbol>` gives precomputed, exact edges — who calls this.
  Add `--direction out` for what it calls, or `--depth N` to walk
  transitively for the full blast radius. For structural questions, skip
  ranking and use this directly.
- Or browse: `graft/INDEX.md` lists every node; follow the links.
- Monorepos and folders of multiple repos rank fairly across sub-projects —
  hits carry `[scope/]` labels naming which one they're from. Narrow with
  `graft ask "<task>" --in <scope>/` once you know where you're working.

If a returned span is truncated ("+N more lines"), open the file at that exact
range before finalizing. Only open source files when a node genuinely lacks a
needed detail, and then at the exact file:line the node points to — never
re-read whole files.

After big code changes, refresh the graph with `graft build` (deterministic,
no API key, $0).
<!-- graft:end -->
