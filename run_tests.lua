#!/usr/bin/env lua5.3
-- Test runner for lua5.3
package.path = "./?.lua;./?/init.lua;" .. os.getenv("HOME") .. "/.luarocks/share/lua/5.3/?.lua;" .. os.getenv("HOME") .. "/.luarocks/share/lua/5.3/?/init.lua;" .. os.getenv("HOME") .. "/.luarocks/lib/luarocks/rocks-5.3/?/?.lua;" .. os.getenv("HOME") .. "/.luarocks/lib/luarocks/rocks-5.3/?.lua;" .. package.path
package.cpath = os.getenv("HOME") .. "/.luarocks/lib/lua/5.3/?.so;" .. package.cpath

arg = arg or {}
require("busted.runner")({standalone = false})
