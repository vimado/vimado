local function _1_(t, val)
  return _G.list(_G.sym("tset"), t, _G.list(_G.sym("+"), _G.list(_G.sym("#"), t), 1), val)
end
local function _3_(_2_, on_fail, ...)
  local binding = _2_[1]
  local err_sym = _2_[2]
  local path = _2_[3]
  local mode = _2_[4]
  local body = {...}
  local result_sym = _G.gensym()
  local do_form = _G.list(_G.sym("do"))
  for _, form in ipairs(body) do
    table.insert(do_form, form)
  end
  return _G.list(_G.sym("let"), _G.sequence(_G.list(binding, err_sym), _G.list(_G.sym("io.open"), path, mode)), _G.list(_G.sym("if"), _G.list(_G.sym("not"), binding), on_fail, _G.list(_G.sym("let"), _G.sequence(result_sym, do_form), _G.list(_G.sym(":"), binding, "close"), result_sym)))
end
return {["push!"] = _1_, ["with-file"] = _3_}
