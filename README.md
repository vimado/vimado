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

In your `rc.lua`, after setting `root.keys()`:

```lua
local fllowm = require("fllowm")
fllowm.setup({
  keybinding = { modkey, "F1" },
  ollama     = { model = "qwen2.5:3b" },
})
```

Press the keybinding to open the chat widget, type your request, and press Enter.

## Configuration

All fields are optional — shown with their defaults:

```lua
fllowm.setup({
  keybinding = { "Mod4", "F1" },        -- toggle keybinding
  ollama = {
    host          = "127.0.0.1",
    port          = 11434,
    model         = "qwen2.5:3b",       -- any model loaded in Ollama
    timeout       = 30,                 -- curl --max-time (seconds)
    history_limit = 20,                 -- max past messages sent to LLM
  },
  widget = {
    width  = 600,
    height = 400,
  },
  spec_path = nil,                      -- path to custom AwesomeWM API spec (nil = bundled)
})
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

## Widget Controls

| Key | Action |
|---|---|
| Enter | Submit |
| Escape | Close widget |
| Page Up / Page Down | Scroll chat history |
| `/clear` | Archive and clear session |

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

# Verify rockspec
luarocks lint fllowm-scm-1.rockspec

# Install locally from source
luarocks make fllowm-scm-1.rockspec --local
```

Unit test command directly:
```bash
lua5.3 run_tests.lua tests/unit/
```
