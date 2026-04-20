(local json (require :dkjson))
(local fennel (require :fennel))

;; State management
(var active? true)

;; Document state: {[uri]: {text: string, symbols: [string], env: table}}
(local docs {})

(local builtins
  {:fn          "(fn name [args] body) — define a function"
   :lambda      "(lambda name [args] body) — fn with arity enforcement"
   :let         "(let [x val] body) — local bindings"
   :local       "(local name val) — module-level immutable binding"
   :var         "(var name val) — mutable binding"
   :set         "(set name val) — mutate a var"
   :if          "(if cond then else) — conditional expression"
   :when        "(when cond body...) — conditional side effects"
   :do          "(do expr...) — sequence of expressions"
   :each        "(each [k v (pairs t)] body) — iterate with side effects"
   :for         "(for [i start stop] body) — numeric loop"
   :while       "(while cond body) — while loop"
   :icollect    "(icollect [_ v (ipairs t)] expr) — collect into array"
   :fcollect    "(fcollect [i 1 10] expr) — collect from range"
   :collect     "(collect [k v (pairs t)] k v) — collect into table"
   :accumulate  "(accumulate [acc init _ v (ipairs t)] expr) — fold/reduce"
   :match       "(match x pat body...) — pattern match, auto-pins locals"
   :case        "(case x pat body...) — pattern match, fresh bindings"
   :case-try    "(case-try expr (fn ...) ...) — chained (values nil err) matching"
   :match-try   "(match-try expr (fn ...) ...) — chained multiple-return matching"
   :values      "(values a b ...) — multiple return values"
   :import-macros "(import-macros {: name} :module) — import compile-time macros"
   :macro       "(macro name [args] body) — define a compile-time macro"
   :macros      "(macros {name (fn [args] body)}) — define macros inline"
   :quote       "(quote expr) — prevent evaluation (also: 'expr)"
   :global      "(global name val) — define a global"
   :lua         "(lua \"raw lua\") — embed raw Lua code"
   :pick-values "(pick-values n expr) — select N return values"
   :assert      "(assert cond msg) — assert condition, raise on false"
   :error       "(error msg level) — raise a Lua error"
   :pcall       "(pcall f args...) — protected call → ok result"
   :xpcall      "(xpcall f handler args...) — protected call with handler"
   :pairs       "(pairs t) — iterate all table entries → k v"
   :ipairs      "(ipairs t) — iterate array entries → i v"
   :next        "(next t key) — next table entry"
   :select      "(select \"#\" ...) — count varargs"
   :tostring    "(tostring x) — convert to string"
   :tonumber    "(tonumber s base) — parse number"
   :type        "(type x) — get Lua type as string"
   :rawget      "(rawget t k) — get field bypassing metamethods"
   :rawset      "(rawset t k v) — set field bypassing metamethods"
   :setmetatable "(setmetatable t mt) — set metatable"
   :getmetatable "(getmetatable t) — get metatable"
   :unpack      "(unpack t i j) — unpack array to values"
   :require     "(require :module) — load a module"
   :print       "(print ...) — print to stdout"})

;; Helper to send notifications (no ID needed)
(fn notify [method params]
  (let [packet {:jsonrpc "2.0" :method method :params params}
        body (json.encode packet)]
    (io.write (string.format "Content-Length: %d\r\n\r\n%s" (length body) body))
    (io.flush)))

;; Helper to send responses to specific requests
(fn respond [id result]
  (let [packet {:jsonrpc "2.0" :id id :result result}
        body (json.encode packet)]
    (io.write (string.format "Content-Length: %d\r\n\r\n%s" (length body) body))
    (io.flush)))

;; Parse error position from Fennel error string (format: "file:line:col: message")
(fn parse-error-position [err]
  (let [line (err:match ":(%d+):%d+:")
        col  (err:match ":%d+:(%d+):")]
    {:line      (if line (- (tonumber line) 1) 0)
     :character (if col  (- (tonumber col) 1)  0)}))

;; Extract symbols defined in Fennel code using fennel.eval in an isolated env.
;; Also compiles to Lua to extract local declarations.
;; Returns {symbols: [string], env: table}.
;; pairs on a table with __index only yields own keys, so inherited _G keys are excluded.
(fn extract-symbols [text]
  (let [env (setmetatable {} {:__index _G})
        (ok _) (pcall fennel.eval text {:env env :compilerEnv _G})]
    (if ok
        (let [(ok2 luacode) (pcall fennel.compileString text)
              symbols (icollect [sym (if ok2 (luacode:gmatch "local%s+([a-zA-Z_][a-zA-Z0-9_]*)") (fn [] nil))] sym)]
          ;; Add any symbols from env (globals, vars set by side effects)
          (each [k _ (pairs env)]
            (table.insert symbols k))
          {:symbols symbols :env env})
        {:symbols [] :env {}})))

;; Analyze code and publish diagnostics, storing document state
(fn analyze! [uri text]
  (let [(ok err) (pcall fennel.compileString text {:filename uri})]
    (if ok
        (let [{: symbols : env} (extract-symbols text)]
          (tset docs uri {:text text :symbols symbols :env env})
          (notify "textDocument/publishDiagnostics" {:uri uri :diagnostics []}))
        (do
          (tset docs uri {:text text :symbols [] :env {}})
          (let [pos  (parse-error-position err)
                diag {:range {:start pos :end {:line pos.line :character pos.character}}
                      :severity 1
                      :message err}]
            (notify "textDocument/publishDiagnostics" {:uri uri :diagnostics [diag]}))))))

;; Get completion items for a document: builtins + extracted symbols
(fn get-completions [uri]
  (let [doc  (. docs uri)
        syms (if (and doc doc.symbols) doc.symbols [])]
    (icollect [k _ (pairs builtins) :into (icollect [_ s (ipairs syms)] {:label s :kind 6})]
      {:label k :kind 3})))

(fn word-at [text line-num char-num]
  (let [lines (icollect [l (text:gmatch "[^\n]*")] l)
        line-text (. lines (+ line-num 1))]
    (when (and line-text (> (length line-text) 0))
      (let [before (line-text:sub 1 char-num)
            after  (line-text:sub (+ char-num 1))
            pre    (or (before:match "[%w%-_?!/%.]*$") "")
            post   (or (after:match  "^[%w%-_?!/%.]*") "")
            tok    (.. pre post)]
        (when (> (length tok) 0) tok)))))

(fn get-hover [uri line-num char-num]
  (let [doc (. docs uri)]
    (if (not doc) {}
        (let [token (word-at doc.text line-num char-num)]
          (if (not token) {}
              (let [builtin-doc (. builtins token)
                    sym-val     (and doc.env (rawget doc.env token))
                    meta-doc    (and sym-val
                                     (fennel.metadata:get sym-val :fnl/docstring))
                    content     (or builtin-doc meta-doc)]
                (if content
                    {:contents {:kind :markdown :value content}}
                    {})))))))

;; Main request handler
(fn handle-msg [msg]
  (pcall
   (fn []
     (when (= msg.method :initialize)
       (respond msg.id
         {:capabilities
          {:textDocumentSync 1
           :completionProvider {:triggerCharacters ["("]}
           :hoverProvider true}}))
     (when (= msg.method "textDocument/didOpen")
       (analyze! msg.params.textDocument.uri msg.params.textDocument.text))
     (when (= msg.method "textDocument/didChange")
       (analyze! msg.params.textDocument.uri
                 (. msg.params.contentChanges 1 :text)))
     (when (= msg.method "textDocument/didClose")
       (tset docs msg.params.textDocument.uri nil))
     (when (= msg.method "textDocument/completion")
       (let [uri   msg.params.textDocument.uri
             items (get-completions uri)]
         (respond msg.id {:isIncomplete false :items items})))
     (when (= msg.method "textDocument/hover")
       (let [uri    msg.params.textDocument.uri
             pos    msg.params.position
             result (get-hover uri pos.line pos.character)]
         (respond msg.id result)))
     (when (= msg.method :shutdown)
       (do (set active? false) (respond msg.id :ok)))
     (when (= msg.method :exit)
       (os.exit 0)))
   (fn [err]
     (notify "textDocument/publishDiagnostics" {:uri "internal" :diagnostics [{:range {:start {:line 0 :character 0} :end {:line 0 :character 80}} :severity 1 :message (tostring err)}]}))))

;; Standard LSP message reading loop
(fn main []
  (while active?
    (let [header (io.read :*l)]
      (if (and header (header:match "Content%-Length: (%d+)"))
          (let [len (tonumber (header:match "Content%-Length: (%d+)"))]
            (io.read :*l) ; Consume empty line
            (let [body (io.read len)
                  (ok msg) (pcall json.decode body)]
              (if ok (handle-msg msg))))
          (set active? false)))))

;; Run only when executed as a script, not when loaded for testing
(when (= 0 (select "#" ...))
  (main))

;; Testable API (returned when required/evaled with args)
{: parse-error-position
 : extract-symbols
 : get-completions
 : word-at
 : get-hover
 : builtins
 : docs}
