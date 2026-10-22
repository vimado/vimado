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

(fn merge-section [defaults over]
  ;; a non-table override is kept as-is so validate can name it
  (if (and (not= over nil) (not= (type over) :table))
      over
      (let [out {}]
        (each [k v (pairs defaults)] (tset out k v))
        (each [k v (pairs (or over {}))] (tset out k v))
        out)))

(fn M.merge [user]
  (local cfg {})
  (set cfg.ollama (merge-section M.defaults.ollama user.ollama))
  (set cfg.widget (merge-section M.defaults.widget user.widget))
  (set cfg.keybinding (or user.keybinding M.defaults.keybinding))
  (set cfg.spec_path user.spec_path)
  cfg)

(fn validate-fields [cfg]
  (let [wtype cfg.widget.type
        api cfg.ollama.api
        kb cfg.keybinding]
    (if (or (not= (type kb) :table)
            (not= (type (. kb 1)) :string)
            (not= (type (. kb 2)) :string))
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

(fn M.validate [cfg]
  (if (not= (type cfg.ollama) :table)
      "config error: ollama must be a table, e.g. { model = 'qwen2.5:3b' }"
      (not= (type cfg.widget) :table)
      "config error: widget must be a table, e.g. { type = 'full' }"
      (validate-fields cfg)))

M
