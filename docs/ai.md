# fllowm

Natural language AwesomeWM control via a local Ollama LLM.

Type what you want in plain English — fllowm sends your request to Ollama along with a live snapshot of your window manager state, then executes the response (with confirmation for anything destructive).

## Requirements

- AwesomeWM 4.3+, Lua 5.3
- [Ollama](https://ollama.ai) running locally
- A model pulled in Ollama (e.g. `ollama pull qwen2.5:3b`)
- LuaRocks

## Installation

```bash
luarocks install fllowm
```

## Setup

In your `rc.lua`, before the wibar setup:

```lua
local fllowm = require("fllowm")
local fl = fllowm.setup({
  keybinding = { modkey, "g" },
  ollama     = { model = "qwen2.5:3b" },
})
```

Then embed the prompt textbox in your wibar:

```lua
s.mywibox:setup {
  layout = wibox.layout.align.horizontal,
  { layout = wibox.layout.fixed.horizontal,
    s.mytaglist,
    fl and fl.textbox or nil,  -- fllowm prompt
  },
  ...
}
```

The prompt is always visible in the wibar. Press the keybinding to focus it, type your request, and press Enter. AI responses arrive as naughty notifications.

## Configuration

All fields are optional — shown with their defaults:

```lua
fllowm.setup({
  keybinding = { "Mod4", "g" },          -- keybinding to focus the prompt
  ollama = {
    host          = "127.0.0.1",
    port          = 11434,
    model         = "qwen2.5:3b",       -- any model loaded in Ollama
    timeout       = 30,                 -- curl --max-time (seconds)
    history_limit = 20,                 -- max past messages sent to LLM
  },
  widget = {
    type   = "simple",                  -- "simple" (wibar prompt) or "full" (floating wibox)
    width  = 600,                       -- used by "full" only
    height = 400,                       -- used by "full" only
  },
  spec_path = nil,                      -- path to custom AwesomeWM API spec (nil = bundled)
})
```

### Widget types

**`"simple"` (default)** — an `awful.prompt` textbox you embed in your wibar. AI responses arrive as naughty notifications. `setup()` returns the chat instance; embed `fl.textbox` in your wibar layout.

**`"full"`** — a floating wibox chat panel that toggles open/closed with the keybinding. `setup()` still returns the instance but the textbox does not need to be embedded.

## Theming

fllowm ships the Nahui OS design system as a ready-made awesomewm theme.

```lua
-- dark mode (default)
beautiful.init(require("fllowm.theme").dark)

-- light mode
beautiful.init(require("fllowm.theme").light)
```

The chat widget reads its colors from `beautiful.*` at creation time,
so it adapts automatically to whichever theme is active.
Call `beautiful.init()` before `fllowm.setup()`.

## Shared Macros

The project provides two shared Fennel macros for idiomatic table manipulation:

| Macro | Use when |
|---|---|
| `(push! t val)` | Appending to a sequential table |
| `(with-file [f err path mode] on-fail & body)` | Opening a file with nil-guard and automatic close |

Import at the top of any `.fnl` file:
```fennel
(import-macros {: push! : with-file} :fllowm.macros)
```

## Predefined Actions

fllowm maps LLM responses to these actions when possible:

| Action | Params |
|---|---|
| `close_client` | `window`, `class`, or `name` |
| `focus_client` | `window`, `class`, or `name` |
| `minimize_client` | `window`, `class`, or `name` |
| `unminimize_client` | `window`, `class`, or `name` |
| `move_client_to_tag` | `window`/`class`/`name` + `tag` |
| `focus_tag` | `name` or `index` |
| `create_tag` | `name`, `layout` |
| `delete_tag` | `name` or `index` |
| `set_layout` | `tag`, `layout` |
| `spawn` | `cmd` |
| `restart_awesome` | — |
| `set_beautiful` | `key`, `value` |

For anything not covered, the LLM falls back to arbitrary Lua code execution.

## Prompt Controls

| Key | Action |
|---|---|
| Enter | Submit |
| Escape | Dismiss prompt (re-focus with keybinding) |
| Up / Down | Browse prompt history |
| `/clear` | Archive and clear session |

The `"full"` widget also supports Page Up / Page Down to scroll chat history.

## Response Types

The LLM responds with a typed JSON envelope:

- **`action`** — runs a predefined action (requires confirmation)
- **`lua`** — executes arbitrary Lua code (requires confirmation, shows code first)
- **`answer`** — displays text (e.g. "you have 3 clients on tag 2")
- **`question`** — asks for clarification

## Security

`type=lua` responses execute arbitrary Lua inside AwesomeWM. User confirmation is the only safety gate — this is intentional for power users. Treat your Ollama model as trusted.

## Development

```bash
# Run unit tests
make test-unit

# Run integration tests (requires Xvfb + awesome-client)
make test-integration

# Run both
make test

# Generate spec from markdown
make gen-spec

# Compile all Fennel source to Lua
make compile-fennel

# Verify compiled output matches source (CI drift guard)
make check-compiled

# Verify rockspec
luarocks lint fllowm-scm-1.rockspec

# Install locally from source
luarocks make fllowm-scm-1.rockspec --local

# Demo in Xephyr
make demo-xephyr

# Dev workflow: compile + launch xpra demo (log at ./awesome-dev.log)
make dev

# Override Ollama connection for any demo/dev target
OLLAMA_HOST=192.168.1.10 OLLAMA_PORT=11434 OLLAMA_MODEL=llama3 make dev

# Watch src/fllowm/ and hot-reload AwesomeWM on .fnl changes
make watch

# Run Fennel LSP tests (requires lua5.4)
make test-fennel-ls
```

Unit test command directly:
```bash
lua5.3 run_tests.lua tests/unit/
```

## Contributing

Editing source requires [Fennel](https://fennel-lang.org/) 1.5.1:

```bash
luarocks --lua-version 5.3 install fennel 1.5.1-1
```

All 11 modules are written in Fennel (`.fnl`) under `src/fllowm/`. After editing, compile and run tests:

```bash
make compile-fennel
make test-unit
```

`fllowm/*.lua` is generated output -- do not edit it directly.
