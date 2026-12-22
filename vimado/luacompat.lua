-- Lua 5.1 (LuaJIT) / 5.3 seam for the pure modules (#451, epic #449, ADR 0024).
-- On 5.3 every member IS the built-in, so behaviour there is unchanged. Pure.
-- LuaJIT has no integer subtype: math_type / tointeger answer for "integral number".

local M = {}

M.unpack = table.unpack or rawget(_G, "unpack")
M.pack = table.pack or function(...) return { n = select("#", ...), ... } end
-- require's searchers: package.searchers on 5.3, package.loaders on 5.1
M.searchers = package.searchers or rawget(package, "loaders")

---- integers ----------------------------------------------------------------

local MAXINT = 2 ^ 53 -- exact-integer range of a double

if math.type then
  M.math_type, M.tointeger = math.type, math.tointeger
else
  function M.math_type(x)
    if type(x) ~= "number" then return nil end
    if x == x and x > -MAXINT and x < MAXINT and x % 1 == 0 then return "integer" end
    return "float"
  end
  function M.tointeger(x)
    if type(x) == "number" and M.math_type(x) == "integer" then return x end
    return nil
  end
end

--- true for a number with an integral value (5.3: integer subtype; LuaJIT: any integral double)
function M.is_integer(x) return M.math_type(x) == "integer" end

--- floor division, 5.3's `a // b` for LuaJIT: floors toward -inf; a float operand gives a float
--- (5.3), otherwise an integer. Beyond 2^53 the quotient is inexact (a / b is a double).
function M.idiv(a, b)
  local q = math.floor(a / b)
  if math.type and (math.type(a) == "float" or math.type(b) == "float") then return q + 0.0 end
  return q
end

--- tostring of a float as 5.3 prints it: an integral value keeps its ".0" (LuaJIT prints "0")
function M.float_str(x)
  local s = tostring(x)
  if s:find("^-?%d+$") then s = s .. ".0" end
  return s
end

---- utf8 --------------------------------------------------------------------

local function build_utf8()
  local u = {}
  u.charpattern = "[%z\1-\127\194-\253][\128-\191]*" -- 5.1 patterns have no \0

  local function enc(cp)
    if cp < 0x80 then return string.char(cp) end
    if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40) end
    if cp < 0x10000 then
      return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
    end
    return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40,
      0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  end

  -- stricter than 5.3's utf8 (which accepts surrogates and up to 2^31): both are invalid here, fine for vimado
  -- strict decode at byte i: codepoint, next byte index; nil when invalid (no overlongs,
  -- surrogates or > U+10FFFF, as 5.3's non-lax utf8)
  local function dec(s, i)
    local c = s:byte(i)
    if not c then return nil end
    if c < 0x80 then return c, i + 1 end
    local n, cp, min
    if c >= 0xF0 and c <= 0xF4 then n, cp, min = 3, c - 0xF0, 0x10000
    elseif c >= 0xE0 then n, cp, min = 2, c - 0xE0, 0x800
    elseif c >= 0xC2 and c < 0xE0 then n, cp, min = 1, c - 0xC0, 0x80
    else return nil end
    if c >= 0xF5 then return nil end
    for k = 1, n do
      local b = s:byte(i + k)
      if not b or b < 0x80 or b > 0xBF then return nil end
      cp = cp * 0x40 + (b - 0x80)
    end
    if cp < min or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF) then return nil end
    return cp, i + n + 1
  end

  local function posrel(pos, len)
    if pos >= 0 then return pos end
    if -pos > len then return 0 end
    return len + pos + 1
  end

  function u.char(...)
    local out = {}
    for k = 1, select("#", ...) do
      local cp = select(k, ...)
      if type(cp) ~= "number" or cp < 0 or cp > 0x10FFFF or cp % 1 ~= 0 then
        error(("bad argument #%d to 'char' (value out of range)"):format(k), 2)
      end
      out[k] = enc(cp)
    end
    return table.concat(out)
  end

  function u.len(s, i, j)
    i, j = posrel(i or 1, #s), posrel(j or -1, #s)
    if i < 1 or i > #s + 1 then error("bad argument #2 to 'len' (initial position out of bounds)", 2) end
    if j > #s then error("bad argument #3 to 'len' (final position out of bounds)", 2) end
    local n = 0
    while i <= j do
      local _, nxt = dec(s, i)
      if not nxt then return nil, i end
      i, n = nxt, n + 1
    end
    return n
  end

  function u.codepoint(s, i, j)
    i = posrel(i or 1, #s)
    j = posrel(j or i, #s)
    if i < 1 then error("bad argument #2 to 'codepoint' (out of bounds)", 2) end
    if j > #s then error("bad argument #3 to 'codepoint' (out of bounds)", 2) end
    local out = {}
    while i <= j do
      local cp, nxt = dec(s, i)
      if not cp then error("invalid UTF-8 code", 2) end
      out[#out + 1], i = cp, nxt
    end
    return M.unpack(out)
  end

  local function iscont(s, i) local b = s:byte(i); return b and b >= 0x80 and b < 0xC0 end

  function u.offset(s, n, i)
    local len = #s
    i = posrel(i or (n > 0 and 1 or len + 1), len)
    if i < 1 or i > len + 1 then error("bad argument #3 to 'offset' (position out of bounds)", 2) end
    if n == 0 then
      while i > 1 and iscont(s, i) do i = i - 1 end
      return i
    end
    if iscont(s, i) then error("initial position is a continuation byte", 2) end
    if n < 0 then
      while n < 0 and i > 1 do
        repeat i = i - 1 until i <= 1 or not iscont(s, i)
        n = n + 1
      end
    else
      n = n - 1
      while n > 0 and i <= len do
        repeat i = i + 1 until not iscont(s, i)
        n = n - 1
      end
    end
    if n == 0 then return i end
    return nil
  end

  function u.codes(s)
    return function(str, i)
      if i > 0 then -- step over the previous character
        repeat i = i + 1 until not iscont(str, i)
      else
        i = 1
      end
      if i > #str then return nil end
      local cp = dec(str, i)
      if not cp then error("invalid UTF-8 code", 2) end
      return i, cp
    end, s, 0
  end

  return u
end

-- somewm on LuaJIT sets a global utf8 stub whose every field raises: look for a real len (#455)
local builtin = rawget(_G, "utf8")
M.utf8 = builtin and rawget(builtin, "len") and builtin or build_utf8()
M._build_utf8 = build_utf8 -- the specs run the pure version on 5.3 too

return M
