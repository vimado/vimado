local xkbmap = require("vimado.xkbmap")
local bindings = require("vimado.bindings")

-- `xkbcli compile-keymap --layout de,fr` (libxkbcommon 1.13), cut to the keys
-- the specs read; the layout is xkbcli's own
local DE_FR = [[
xkb_keymap {
xkb_keycodes "evdev_aliases(qwertz)" {
	minimum = 8;
	maximum = 708;
	<ESC>                = 9;
	<AE01>               = 10;
	<AE02>               = 11;
	<AE03>               = 12;
	<AE04>               = 13;
	<AE05>               = 14;
	<AE06>               = 15;
	<AE07>               = 16;
	<AE08>               = 17;
	<AE09>               = 18;
	<AE10>               = 19;
	<AB08>               = 59;
	<FK01>               = 67;
	<RALT>               = 108;
	alias <ALGR>         = <RALT>;
};
xkb_types "complete" {
	type "ONE_LEVEL" {
		modifiers= none;
		level_name[1]= "Any";
	};
};
xkb_symbols "pc_de_fr_2_inet(evdev)" {
	name[1]="German";
	name[2]="French";

	key <ESC>                {	[          Escape ] };
	key <AE01>               {
		symbols[1]= [               1,          exclam,     onesuperior,      exclamdown ],
		symbols[2]= [       ampersand,               1,     onesuperior,      exclamdown ]
	};
	key <AE02>               {
		symbols[1]= [               2,        quotedbl,     twosuperior,       oneeighth ],
		symbols[2]= [          eacute,               2,      asciitilde,       oneeighth ]
	};
	key <AE03>               {
		symbols[1]= [               3,         section,   threesuperior,        sterling ],
		symbols[2]= [        quotedbl,               3,      numbersign,        sterling ]
	};
	key <AE04>               {
		symbols[1]= [               4,          dollar,      onequarter,        currency ],
		symbols[2]= [      apostrophe,               4,       braceleft,          dollar ]
	};
	key <AE05>               {
		symbols[1]= [               5,         percent,         onehalf,    threeeighths ],
		symbols[2]= [       parenleft,               5,     bracketleft,    threeeighths ]
	};
	key <AE06>               {
		symbols[1]= [               6,       ampersand,         notsign,     fiveeighths ],
		symbols[2]= [           minus,               6,             bar,     fiveeighths ]
	};
	key <AE07>               {
		symbols[1]= [               7,           slash,       braceleft,    seveneighths ],
		symbols[2]= [          egrave,               7,           grave,    seveneighths ]
	};
	key <AE08>               {
		symbols[1]= [               8,       parenleft,     bracketleft,       trademark ],
		symbols[2]= [      underscore,               8,       backslash,       trademark ]
	};
	key <AE09>               {
		symbols[1]= [               9,      parenright,    bracketright,       plusminus ],
		symbols[2]= [        ccedilla,               9,     asciicircum,       plusminus ]
	};
	key <AE10>               {
		symbols[1]= [               0,           equal,      braceright,          degree ],
		symbols[2]= [          agrave,               0,              at,          degree ]
	};
	key <AB08>               {
		symbols[1]= [           comma,       semicolon,  periodcentered,        multiply ],
		symbols[2]= [       semicolon,          period,           U2022,        multiply ]
	};
	key <FK01>               {
		type= "CTRL+ALT",
		symbols[1]= [              F1,              F1,              F1,              F1, XF86Switch_VT_1 ]
	};
	key <RALT>               {
		type= "ONE_LEVEL",
		symbols[1]= [ ISO_Level3_Shift ],
		symbols[2]= [ ISO_Level3_Shift ]
	};
	modifier_map Mod5 { <LVL3>, <MDSW> };
};
};
]]

-- one group, written without symbols[n] (xkbcli --layout us), with actions
local US = [[
xkb_keymap {
xkb_keycodes "evdev" {
	<AE01> = 10;
	<AB08> = 59;
	<LVL3> = 92;
};
xkb_symbols "pc_us" {
	key <AE01>               {	[               1,          exclam ] };
	key <AB08>               {	[           comma,            less ] };
	key <LVL3>               {
		repeat= No,
		symbols[1]= [ ISO_Level3_Shift ],
		actions[1]= [ SetMods(modifiers=LevelThree) ]
	};
};
};
]]

-- the characters the keygrabber reports, as awesome._get_key_name gives them
local CHARS = { exclam = "!", quotedbl = '"', section = "§", dollar = "$", percent = "%",
  ampersand = "&", slash = "/", parenleft = "(", parenright = ")", equal = "=", eacute = "é",
  apostrophe = "'", minus = "-", egrave = "è", underscore = "_", ccedilla = "ç", agrave = "à" }
local function char(name) return CHARS[name] or (#name == 1 and name or nil) end

describe("xkbmap.argv", function()
  it("passes the set RMLVO fields, leaves empty ones to the environment", function()
    assert.are.same({ "xkbcli", "compile-keymap", "--layout", "de,fr", "--options", "grp:alt_shift_toggle" },
      xkbmap.argv({ layout = "de,fr", variant = "", options = "grp:alt_shift_toggle" }))
    assert.are.same({ "xkbcli", "compile-keymap" }, xkbmap.argv(nil))
  end)
end)

describe("xkbmap.parse", function()
  local map = xkbmap.parse(DE_FR)
  it("reads each key's groups by keycode", function()
    assert.are.same({ "1", "exclam", "onesuperior", "exclamdown" }, map[10][1])
    assert.are.same({ "ampersand", "1", "onesuperior", "exclamdown" }, map[10][2])
    assert.are.same({ "Escape" }, map[9][1])
  end)
  it("skips the key type, reads an aliased key", function()
    assert.are.same({ "F1", "F1", "F1", "F1", "XF86Switch_VT_1" }, map[67][1])
    assert.are.same({ "ISO_Level3_Shift" }, map[108][2])
  end)
  it("reads one group without symbols[n], skips actions", function()
    local us = xkbmap.parse(US)
    assert.are.same({ { "1", "exclam" } }, us[10])
    assert.are.same({ { "ISO_Level3_Shift" } }, us[92])
  end)
  it("is nil for no keymap", function()
    assert.is_nil(xkbmap.parse(nil))
    assert.is_nil(xkbmap.parse(""))
  end)
end)

describe("xkbmap.syms -> bindings.digit_fold", function()
  local map = xkbmap.parse(DE_FR)
  local function fold(group) return bindings.digit_fold(xkbmap.syms(map, bindings.DIGIT_CODES, group, char)) end
  it("folds de's shifted digit row (group 0)", function()
    local f = fold(0)
    assert.are.equal(f["1"], f["!"])
    assert.are.equal(f["3"], f["§"])
    assert.are.equal(f["3"], f["section"])
    assert.are.equal(f["0"], f["="])
    assert.is_nil(f["@"])
  end)
  it("folds fr's unshifted symbols in the active group (1)", function()
    local f = fold(1)
    assert.are.equal(f["1"], f["&"])
    assert.are.equal(f["2"], f["é"])
    assert.are.equal(f["2"], f["eacute"])
    assert.are.equal(f["0"], f["à"])
  end)
  it("wraps a group past the key's own", function()
    assert.are.same(fold(0), fold(2))
  end)
end)

describe("xkbmap.levels", function()
  local map = xkbmap.parse(DE_FR)
  it("finds de's semicolon on Shift + comma (group 0)", function()
    local at = xkbmap.levels(map, "semicolon", 0)
    assert.are.same({ { level = 1, base = "comma" } }, at)
    local mods, key = bindings.level_combo({ "Mod4" }, "semicolon", at)
    assert.are.same({ { "Mod4", "Shift" }, "comma" }, { mods, key })
  end)
  it("finds fr's semicolon unshifted (group 1)", function()
    assert.are.same({ { level = 0, base = "semicolon" } }, xkbmap.levels(map, "semicolon", 1))
  end)
  it("is empty for a keysym the group lacks", function()
    assert.are.same({}, xkbmap.levels(map, "at", 0))
  end)

  it("names what Shift types on a key, per layout", function()
    assert.are.equal("semicolon", xkbmap.shifted(map, "comma", 0))
    assert.are.equal("period", xkbmap.shifted(map, "semicolon", 1)) -- fr
    assert.is_nil(xkbmap.shifted(map, "semicolon", 0))
  end)
end)
