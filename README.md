# fllowm

Natural language AwesomeWM control via a local Ollama LLM.

## Installation

    luarocks install fllowm

## Setup (rc.lua)

    local fllowm = require("fllowm")
    fllowm.setup({
      keybinding = { modkey, "F1" },
      ollama = { model = "qwen2.5:3b" },
    })

Call `fllowm.setup()` **after** setting `root.keys()` in your rc.lua.

## Security

`type=lua` responses execute arbitrary Lua inside AwesomeWM. User confirmation is the only safety gate — this is intentional for power users.
