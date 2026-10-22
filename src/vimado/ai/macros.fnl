{:push!
 ; Quasiquote (`...) is unavailable here because macros.fnl is compiled as a
 ; plain module (not inside a macro body), so symbols cannot be used at
 ; compile time. Manual AST construction via _G.list/_G.sym is required.
 (fn [t val]
   (_G.list (_G.sym :tset) t
            (_G.list (_G.sym :+) (_G.list (_G.sym :#) t) 1)
            val))

 :with-file
 (fn [[binding err-sym path mode] on-fail ...]
   (local body [...])
   (local result-sym (_G.gensym))
   (local do-form (_G.list (_G.sym :do)))
   (each [_ form (ipairs body)]
     (table.insert do-form form))
   (_G.list
     (_G.sym :let)
     (_G.sequence
       (_G.list binding err-sym)
       (_G.list (_G.sym :io.open) path mode))
     (_G.list
       (_G.sym :if)
       (_G.list (_G.sym :not) binding)
       on-fail
       (_G.list
         (_G.sym :let)
         (_G.sequence result-sym do-form)
         (_G.list (_G.sym ":") binding :close)
         result-sym))))}
