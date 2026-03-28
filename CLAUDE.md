# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

This is a plugin for AwesomeWM.

Read the AwesomeWM doc in /usr/share/doc/awesome

Always check which version of lua is using the current awesome environment when installing packages with `awesome --version`. Usually is 5.3, but it may differ for `awesome-luajit`.

## Project Structure

| File | Responsibility |
|---|---|
| `fllowm/config.lua` | Defaults, `merge(user_cfg)`, `validate(cfg)` |
| `fllowm/history.lua` | Persistent JSON chat log: `load`, `save`, `append`, `trim`, `archive` |
| `fllowm/spec.lua` | Embedded AwesomeWM API mini-spec string (generated from `spec/awesome-api.md`) |
| `fllowm/context.lua` | `snapshot_state()`, `build_system_prompt()`, `build_messages()` |
| `fllowm/ollama.lua` | `build_request()`, `parse_response()`, `send()` via `awful.spawn.easy_async` |
| `fllowm/actions.lua` | Registry of 12 predefined actions; `find(name)`, `descriptions()` |
| `fllowm/widget.lua` | wibox chat UI: `create(cfg)` returns instance with `show/hide/toggle/add_message/...` |
| `fllowm/init.lua` | `setup(cfg)` entry point — wires all modules, registers keybinding |

## Common Make Targets

| Target | Purpose |
|---|---|
| `make test-unit` | Unit tests, no X required |
| `make test-integration` | Smoke tests via Xvfb + awesome-client |
| `make test` | Both |
| `make gen-spec` | Regenerate `fllowm/spec.lua` from `spec/awesome-api.md` |
| `make install` | Runs `gen-spec` then `luarocks make fllowm-scm-1.rockspec` |
| `make demo-xephyr` | Run demo in Xephyr window on `:1` |
| `make demo-xpra` | Run demo under xpra on `:2` |
| `make demo-stop` | Kill Xephyr/xpra demo processes |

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

## Spec Generation

`fllowm/spec.lua` is auto-generated — do not edit it directly. Edit `spec/awesome-api.md` and run `make gen-spec`. The file is a Lua module returning a raw string (long bracket syntax) containing the API spec.

## lua_modules/

The `lua_modules/` directory contains LuaRocks-installed dependencies (dkjson for both Lua 5.3 and 5.4). It is not in `.gitignore` but should generally not be edited directly.
