;; src/vimado/ai/context.fnl
(local gears (require :gears))
(import-macros {: push! : with-file} :vimado.ai.macros)
(local beautiful (require :beautiful))
(local compat (require :vimado.compat))
(local json (require :vimado.vendor.dkjson))
(local history (require :vimado.ai.history))

(local M {})

(fn M.snapshot_state []
  (local snap {:screens [] :tags [] :clients [] :theme {}
               ;; rc.lua convention; lets the LLM spawn the user's terminal
               :terminal (and (= (type _G.terminal) :string) _G.terminal)})
  (for [i 1 (screen.count)]
    (let [s (. screen i)
          g s.geometry]
      (push! snap.screens
             {:index i :x g.x :y g.y :width g.width :height g.height
              :primary (= s.primary true)})
      (each [_ t (ipairs s.tags)]
        (push! snap.tags
               {:name t.name :index t.index :selected (= t.selected true)
                :layout (if t.layout t.layout.name "unknown")
                :screen_index i}))))
  (each [_ c (ipairs (client.get))]
    (let [tags []
          g (: c :geometry)]
      (each [_ t (ipairs (: c :tags))]
        (push! tags t.name))
      (push! snap.clients
             {:id (compat.client_id c) :name c.name :class c.class :instance c.instance
              :pid c.pid :tags tags
              :screen (and c.screen c.screen.index)
              :minimized  (= c.minimized true)
              :maximized  (= c.maximized true)
              :floating   (= c.floating true)
              :sticky     (= c.sticky true)
              :ontop      (= c.ontop true)
              :fullscreen (= c.fullscreen true)
              :focused    (= client.focus c)
              :geometry   {:x g.x :y g.y :width g.width :height g.height}})))
  (let [theme-data (if (= (type beautiful.get) :function)
                       (beautiful.get)
                       beautiful)]
    (each [k v (pairs theme-data)]
      (let [t (type v)]
        (when (or (= t :string) (= t :number) (= t :boolean))
          (tset snap.theme k v)))))
  snap)

(local SYSTEM_PROMPT_TEMPLATE
  "\nYou are vimado AI, an AwesomeWM assistant. You control the window manager via predefined actions or arbitrary Lua code.\n\n## Rules\n1. Respond ONLY with a single JSON object on one line — no prose, no markdown, no code fences.\n2. Use predefined actions when they cover the request. Fall back to `lua` ONLY when no predefined action can fulfill the request.\n3. NEVER call predefined action names (e.g. unminimize_client, set_beautiful) as Lua global functions inside a `lua` envelope — they are not globals. Use the action envelope instead.\n4. If the user's intent is ambiguous, ask a clarifying question.\n5. Client `id` in params refers to the X window ID (`window` field in the state snapshot).\n6. To open a terminal, spawn the `terminal` command from the state snapshot.\n\n## Response Types\n\n{\"type\":\"action\",   \"name\":\"<action_name>\", \"params\":{<params>}}\n{\"type\":\"lua\",      \"code\":\"<lua code string>\"}\n{\"type\":\"question\", \"text\":\"<clarifying question>\"}\n{\"type\":\"answer\",   \"text\":\"<query result>\"}\n\n## Predefined Actions\n%s\n\n## AwesomeWM Lua API Reference\n%s\n\n## Current AwesomeWM State\n%s\n")

(fn load-spec [spec-path]
  (if spec-path
      (with-file [f err spec-path :r]
        (do (gears.debug.print_warning (.. "vimado AI: cannot open spec_path: " (tostring err)))
            (require :vimado.ai.spec))
        (: f :read :*a))
      (require :vimado.ai.spec)))

(fn format-actions [actions-desc]
  (table.concat
    (icollect [_ a (ipairs actions-desc)]
      (string.format "- `%s`: %s. Params: %s"
                     a.name a.description
                     (table.concat (or a.params {}) ", ")))
    "\n"))

(fn M.build_system_prompt [cfg actions-desc]
  (let [spec-content (load-spec cfg.spec_path)
        state-snap   (M.snapshot_state)
        state-json   (json.encode state-snap)
        actions-text (format-actions actions-desc)]
    (string.format SYSTEM_PROMPT_TEMPLATE actions-text spec-content state-json)))

(fn M.build_messages [cfg actions-desc hist input]
  (let [system-content (M.build_system_prompt cfg actions-desc)
        msgs [{:role :system :content system-content}]
        trimmed (history.trim hist cfg.ollama.history_limit)]
    (each [_ m (ipairs trimmed)]
      (push! msgs {:role m.role :content m.content}))
    (push! msgs {:role :user :content input})
    msgs))

M
