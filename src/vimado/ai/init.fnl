;; src/vimado/ai/init.fnl
(local gears   (require :gears))
(import-macros {: push!} :vimado.ai.macros)
(local awful   (require :awful))
(local naughty (require :naughty))
(local json    (require :vimado.vendor.dkjson))
(local config  (require :vimado.ai.config))
(local history (require :vimado.ai.history))
(local context (require :vimado.ai.context))
(local ollama  (require :vimado.ai.ollama))
(local actions (require :vimado.ai.actions))

(local M {})

(fn M.setup [user-cfg]
  (local user-cfg (or user-cfg {}))
  (let [cfg (config.merge user-cfg)
        err (config.validate cfg)]
    (when err
      (gears.debug.print_warning (.. "vimado AI: " err))
      (naughty.notify {:title "vimado AI error" :text err})
      (lua "return"))
    (let [hist-path (history.default_path)]
      (history.ensure_dir hist-path)
      (var hist (history.load hist-path))
      (let [widget-mod (if (= cfg.widget.type :full)
                           (require :vimado.ai.widget)
                           (require :vimado.ai.prompt_widget))
            chat (widget-mod.create cfg)]

        (set chat._on_input_cb
             (fn [input]
               (when chat._loading
                 (: chat :add_message :error "still thinking...")
                 (lua "return"))
               (: chat :add_message :user input)
               (let [msgs (context.build_messages cfg (actions.descriptions) hist input)]
                 (push! hist {:role :user :content input :ts (os.time)})
                 (history.save hist-path hist)
                 (: chat :set_loading true)
                 (ollama.send cfg msgs
                   (fn [envelope]
                     (: chat :set_loading false)
                     (M._dispatch chat cfg hist hist-path envelope))
                   (fn [error-msg]
                     (: chat :set_loading false)
                     ;; errors are not persisted to history; keep a trace in the log
                     (gears.debug.print_warning (.. "vimado AI: " error-msg))
                     (: chat :add_message :error error-msg)
                     (when (not chat._visible)
                       (naughty.notify {:title "vimado AI: Ollama error" :text error-msg})))))))

        (set chat._on_clear_cb
             (fn []
               (history.archive hist-path)
               (set hist {})
               (: chat :clear)
               (: chat :add_message :assistant "Session cleared.")))

        (let [mod (. cfg.keybinding 1)
              key (. cfg.keybinding 2)]
          ;; Defer until after rc.lua completes so root.keys(globalkeys) doesn't
          ;; overwrite our keybinding (startup signal fires after config is loaded).
          (awesome.connect_signal :startup
            (fn []
              (root.keys (gears.table.join (root.keys)
                (awful.key [mod] key
                  (fn [] (: chat :toggle))
{:description "Toggle vimado AI chat" :group "vimado ai"}))))))

(ollama.list_models cfg
                     (fn [models-text]
                       (: chat :add_message :assistant (.. "vimado AI — Available models:\n" models-text))
                       (naughty.notify {:title "vimado AI" :text (.. "vimado AI — Available models:\n" models-text) :timeout 5}))
                     (fn [err]
                       (: chat :add_message :assistant err)
                       (naughty.notify {:title "vimado AI" :text err :timeout 5})))

          (set M._chat chat)
          (awesome.emit_signal "vimado::ai_ready" chat)
          chat))))

;; Record a reply the LLM got wrong so it sees the mistake next turn
;; (and so it leaves a trace in the log instead of vanishing).
(fn reject [chat hist hist-path msg]
  (gears.debug.print_warning (.. "vimado AI: " msg))
  (: chat :add_message :error msg)
  (push! hist {:role :assistant :content (.. "Error: " msg) :ts (os.time)})
  (history.save hist-path hist))

(fn M._dispatch [chat cfg hist hist-path envelope]
  (if (or (= envelope.type :answer) (= envelope.type :question))
      (do
        (: chat :add_message :assistant (or envelope.text ""))
        (push! hist {:role :assistant :content (or envelope.text "") :ts (os.time)})
        (history.save hist-path hist))

      (= envelope.type :action)
      (let [action (actions.find envelope.name)]
        (if (not action)
            (reject chat hist hist-path (.. "Unknown action: " (tostring envelope.name)))
            (let [params-str (if envelope.params
                                 (let [parts []]
                                   (each [k v (pairs envelope.params)]
                                     (push! parts (.. k "=" (tostring v))))
                                   (.. " (" (table.concat parts ", ") ")"))
                                 "")
                  confirm-text (string.format "Execute action `%s`%s?"
                                              envelope.name params-str)]
              (: chat :prompt_confirm confirm-text
                (fn []
                  (let [(ok exec-err) (pcall action.execute (or envelope.params {}))]
                    (if ok
                        (do
                          (: chat :add_message :assistant "Done.")
                          (push! hist {:role :assistant
                                       :content (json.encode {:type :action
                                                              :name envelope.name
                                                              :params (or envelope.params {})})
                                       :ts (os.time) :executed true}))
                        (do
                          (: chat :add_message :error (tostring exec-err))
                          (push! hist {:role :assistant
                                       :content (.. "Error: " (tostring exec-err))
                                       :ts (os.time)})))
                    (history.save hist-path hist)))
                (fn []
                  (: chat :add_message :assistant "Cancelled."))))))

      (= envelope.type :lua)
      (let [code (or envelope.code "")]
        (: chat :add_message :code code)
        (: chat :prompt_confirm "EXECUTE the Lua code shown above?"
          (fn []
            (let [(fn-val load-err)
                  (if (= _VERSION "Lua 5.1")
                      (loadstring code)
                      (let [exec-env (setmetatable {"awful" (require "awful") "gears" (require "gears") "client" _G.client "beautiful" _G.beautiful "awesome" _G.awesome "tag" _G.tag "screen" _G.screen "mouse" _G.mouse "spawn" awful.spawn "_G" _G} {:__index _G})]
                        (load code "vimado_ai_lua" "t" exec-env)))]
              (if (not fn-val)
                  (: chat :add_message :error
                     (.. "Lua syntax error: " (tostring load-err)))
                  (let [(ok run-err) (pcall fn-val)]
                    (if ok
                        (do
                          (: chat :add_message :assistant "Lua executed.")
                          (push! hist {:role :assistant
                                       :content (.. "Executed: " code)
                                       :ts (os.time) :executed true}))
                        (do
                          (: chat :add_message :error
                             (.. "Lua runtime error: " (tostring run-err)))
                          (push! hist {:role :assistant
                                       :content (.. "Error: " (tostring run-err))
                                       :ts (os.time)})))
                    (history.save hist-path hist)))))
          (fn []
            (: chat :add_message :assistant "Cancelled."))))

      (do
        (: chat :add_message :assistant (json.encode envelope))
        (reject chat hist hist-path
                (.. "Unsupported response type: " (tostring envelope.type))))))

M
