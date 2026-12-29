-- spec/helpers/no_lgi.lua — .busted loads it before every run (test-luajit's too): the specs run
-- without lgi, installed or not. awesome brings lgi and Gdk 3 on Ubuntu, for the Lua its busted runs
-- on: vimado/digitrow.lua would read the host's keymap, and Gdk ends the whole run without a display.
-- A spec that needs lgi puts a stand-in in package.loaded.
package.preload.lgi = function() error("lgi is hidden in unit tests", 0) end
