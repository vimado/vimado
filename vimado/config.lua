-- vimado/config.lua — the live, resolved config every module reads.
-- Starts as the defaults; require("vimado").setup() swaps in the user's
-- settings in place. To customize, see docs/CUSTOMIZING.md, not this file.
-- Pure: no AwesomeWM requires.
local settings = require("vimado.settings")

-- the checkout this module lives in: theme.lua, fonts/ and bin/ are found
-- relative to it, so the library works from any directory on package.path.
local src = debug.getinfo(1, "S").source:gsub("^@", "")
local root = src:match("^(.*/)vimado/config%.lua$") or "./"
if root:sub(1, 1) ~= "/" then root = (os.getenv("PWD") or ".") .. "/" .. root:gsub("^%./", "") end

return (settings.resolve(nil, { root = root }))
