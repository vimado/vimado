# CLAUDE.md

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

## Running Tests

```bash
# All unit tests (no X required)
make test-unit

# Directly
lua5.3 run_tests.lua tests/unit/
```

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

Located in `tests/integration/`. Require Xvfb and `awesome-client`:

```bash
make test-integration
```

These are smoke tests only — they verify fllowm loads inside a live AwesomeWM instance against a mock Ollama server.
