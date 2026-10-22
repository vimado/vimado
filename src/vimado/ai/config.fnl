;; src/vimado/ai/config.fnl
(local M {})

(set M.defaults
     {:ollama {:host "127.0.0.1"
               :port 11434
               :model "qwen2.5:3b"
               :timeout 30
               :history_limit 20
               :api "ollama"}
      :keybinding ["Mod4" "g"]
      ;; vimado has no wibar slot for the simple prompt: default to the floating panel
      :widget {:type "full"
               :width 600
               :height 400}
      :spec_path nil})

(fn M.merge [user]
  (local cfg {})
  (set cfg.ollama {})
  (each [k v (pairs M.defaults.ollama)]
    (tset cfg.ollama k v))
  (when user.ollama
    (each [k v (pairs user.ollama)]
      (tset cfg.ollama k v)))
  (set cfg.widget {})
  (each [k v (pairs M.defaults.widget)]
    (tset cfg.widget k v))
  (when user.widget
    (each [k v (pairs user.widget)]
      (tset cfg.widget k v)))
  (set cfg.keybinding (or user.keybinding M.defaults.keybinding))
  (set cfg.spec_path user.spec_path)
  cfg)

(fn M.validate [cfg]
  (let [wtype (and cfg.widget cfg.widget.type)
        api cfg.ollama.api]
    (if (not= (type cfg.keybinding) :table)
        "config error: keybinding must be a table, e.g. { modkey, 'F1' }"
        (or (not= (type cfg.ollama.port) :number)
            (< cfg.ollama.port 1)
            (> cfg.ollama.port 65535))
        "config error: ollama.port must be 1–65535"
        (or (not= (type cfg.ollama.timeout) :number)
            (<= cfg.ollama.timeout 0))
        "config error: ollama.timeout must be > 0"
        (or (not= (type cfg.ollama.history_limit) :number)
            (< cfg.ollama.history_limit 1))
        "config error: ollama.history_limit must be >= 1"
        (and (not= wtype :simple) (not= wtype :full))
        "config error: widget.type must be 'simple' or 'full'"
        (and (not= api "ollama") (not= api "openai"))
        "config error: ollama.api must be 'ollama' or 'openai'"
        nil)))

M
