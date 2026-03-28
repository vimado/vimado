package = "fllowm"
version = "scm-1"

source = {
  url = "git+https://github.com/user/fllowm.git",
}

description = {
  summary  = "Natural language AwesomeWM control via Ollama LLM",
  homepage = "https://github.com/user/fllowm",
  license  = "MIT",
}

dependencies = {
  "lua >= 5.1",
  "dkjson >= 2.5",
}

build = {
  type    = "builtin",
  modules = {
    ["fllowm"]          = "fllowm/init.lua",
    ["fllowm.config"]   = "fllowm/config.lua",
    ["fllowm.history"]  = "fllowm/history.lua",
    ["fllowm.context"]  = "fllowm/context.lua",
    ["fllowm.ollama"]   = "fllowm/ollama.lua",
    ["fllowm.actions"]  = "fllowm/actions.lua",
    ["fllowm.widget"]   = "fllowm/widget.lua",
    ["fllowm.spec"]     = "fllowm/spec.lua",
  },
}
