# vimado AI

Natural-language control of vimado through a local [Ollama](https://ollama.ai) model.

Type what you want in plain English. vimado AI sends the request to Ollama with a live
snapshot of the window manager's state, then runs the reply. Anything that changes
your session asks for confirmation first.

## Requirements

- [Ollama](https://ollama.ai) running locally, with a model pulled (e.g. `ollama pull qwen2.5:3b`)
- `curl`

JSON comes from the bundled `vimado/vendor/dkjson.lua`; nothing else to install.

## Enable

vimado AI is off by default. Turn it on in `~/.config/vimado/config.lua`:

```lua
return {
  ai = true,                                  -- defaults below
  -- ai = { ollama = { model = "llama3.2:3b" } },  -- or override some of them
}
```

Restart awesome (`mod+shift+z R`), then press `mod+g` to toggle the chat panel. With `ai = false`
the module isn't even loaded. If Ollama can't be reached, vimado still starts and vimado AI
says so in a notification.

## Configuration

Every field is optional; these are the defaults:

```lua
ai = {
  keybinding = { modkey, "g" },          -- toggles the chat (modkey from your config)
  ollama = {
    host          = "127.0.0.1",
    port          = 11434,
    model         = "qwen2.5:3b",       -- any model loaded in Ollama
    timeout       = 30,                 -- curl --max-time (seconds)
    history_limit = 20,                 -- max past messages sent to the LLM
    api           = "ollama",           -- "ollama" (/api/chat) or "openai" (/v1/chat/completions)
    max_tokens    = 1024,               -- reply length cap
  },
  widget = {
    type   = "full",                    -- "full" (floating panel) or "simple" (prompt)
    width  = 600,                       -- "full" only
    height = 400,                       -- "full" only
    prompt = nil,                       -- "simple" only: the prompt text
  },
  spec_path = nil,                      -- custom AwesomeWM API spec (nil = bundled)
}
```

Validation: `ollama.port` 1-65535, `timeout` > 0, `history_limit` >= 1, `widget.type` `"full"` or
`"simple"`, `ollama.api` `"ollama"` or `"openai"`; a bad value disables vimado AI with an error.
Unknown keys at the top of `ai` are dropped.

**`"full"`** (default) is a floating chat panel that the keybinding opens and closes.
**`"simple"`** is an `awful.prompt` textbox with replies as notifications. vimado's bar has no
slot for it, so use it only from your own `rc.lua` (`require("vimado.ai").setup{...}` returns
the instance; embed its `textbox`).

The chat reads its colours from `beautiful.*` when it is created, so it follows the active
vimado theme. `vimado.ai.theme` (nahui dark/light) is kept for the upcoming nahui skin.

Chat history is kept in `$XDG_DATA_HOME/vimado/ai-history.json` and prompt history in
`$XDG_DATA_HOME/vimado/ai-prompt-history`. Before the merge these lived in `~/.local/share/fllowm/`;
move them over if you want to keep them.

## Predefined Actions

vimado AI maps LLM responses to these actions when possible:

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

## From the palette

With vimado AI on, `ask <question>` or `ai <question>` in the command palette (`mod+:`) collapses it to
one "ask vimado" row; `enter` opens the chat and sends the question, as if typed there
([KEYBINDINGS.md](KEYBINDINGS.md)).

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

The source is Fennel in `src/vimado/ai/*.fnl`. `vimado/ai/*.lua` is compiled from it and committed,
so awesome needs no Fennel at runtime. Never edit the `.lua` side.

```bash
make compile-fennel    # after editing a .fnl
make check             # includes check-compiled: fails if vimado/ai/*.lua is stale
make gen-spec          # after editing src/vimado/ai/awesome-api.md
make test-integration  # awesome under xvfb against a mock Ollama
```

Editing needs [Fennel](https://fennel-lang.org/) 1.5.1 or newer (1.6.1 compiles identical output).
Specs are Lua, in `spec/ai/`, using the awesome mock in `spec/helpers/awesome_mock.lua`.

### Shared macros

The project provides two shared Fennel macros for idiomatic table manipulation:

| Macro | Use when |
|---|---|
| `(push! t val)` | Appending to a sequential table |
| `(with-file [f err path mode] on-fail & body)` | Opening a file with nil-guard and automatic close |

Import at the top of any `.fnl` file:
```fennel
(import-macros {: push! : with-file} :vimado.ai.macros)
```
