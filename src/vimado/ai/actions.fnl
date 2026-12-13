;; src/vimado/ai/actions.fnl
(local M {})
(local awful (require :awful))
(local beautiful (require :beautiful))
(local compat (require :vimado.compat))

(fn find-clients [params]
  (if params.window
      (icollect [_ c (ipairs (client.get))]
        (when (= (compat.client_id c) params.window) c))
      (or params.class params.name)
      (icollect [_ c (ipairs (client.get))]
        ;; LLMs rarely get WM_CLASS casing right ("xterm" vs "XTerm")
        (if (and params.class
                 (= (: (tostring c.class) :lower) (: (tostring params.class) :lower)))
            c
            (and params.name (= c.name params.name))
            c))
      ;; no matcher specified - return all clients
      (icollect [_ c (ipairs (client.get))] c)))

;; Fail loudly so a bad match shows an error instead of a false "Done."
;; Only callers passing all-ok may act on every client when no matcher is
;; given; otherwise an empty `{}` from the LLM would e.g. close every window.
(fn require-clients [params all-ok]
  (when (and (not all-ok)
             (not (or params.window params.class params.name)))
    (error "no client specified: give window, class or name" 0))
  (let [cs (find-clients params)]
    (when (= (# cs) 0)
      (error (.. "no matching client (window=" (tostring params.window)
                 " class=" (tostring params.class)
                 " name=" (tostring params.name) ")") 0))
    cs))

(fn find-tag [name-or-index]
  (let [s (awful.screen.focused)]
    (if (= (type name-or-index) :number)
        (. s.tags name-or-index)
        (let [t (awful.tag.find_by_name s (tostring name-or-index))]
          (if t
              t
              (let [idx (tonumber name-or-index)]
                (and idx (. s.tags idx))))))))

(fn require-tag [name-or-index]
  (or (find-tag name-or-index)
      (error (.. "no such tag: " (tostring name-or-index)) 0)))

(fn resolve-layout [name]
  (let [suit awful.layout.suit
        layout-map {:tile suit.tile
                    :tileleft suit.tile.left
                    :tilebottom suit.tile.bottom
                    :floating suit.floating
                    :max suit.max
                    :spiral suit.spiral
                    :dwindle suit.spiral.dwindle
                    :fair suit.fair
                    :fairh suit.fair.horizontal
                    :bsp (require :vimado.layouts.bsp)}]
    ;; fail fast: a typo must not silently become tile
    (or (. layout-map (: (tostring name) :lower))
        (error (.. "unknown layout: " (tostring name)) 0))))

(set M.registry
     [{:name :close_client
       :description "Close matching client(s)"
       :params [:window :class :name]
       :execute (fn [params]
                  ;; through the freezer, like ^W c: a frozen client
                  ;; can't answer WM_DELETE_WINDOW, so thaw it first (#169)
                  (each [_ c (ipairs (require-clients params))]
                    ((. (require :vimado.freezer) :close) c)))}
      {:name :focus_client
       :description "Focus a client"
       :params [:window :class :name]
       :execute (fn [params]
                  (let [c1 (. (require-clients params) 1)]
                    (set client.focus c1)
                    (: c1 :raise)))}
      {:name :minimize_client
       :description "Minimize client(s)"
       :params [:window :class :name]
       :execute (fn [params]
                  (each [_ c (ipairs (require-clients params))]
                    (set c.minimized true)))}
      {:name :unminimize_client
       :description "Restore (unminimize) minimized client(s). Use window/class/name to match; omit all to restore every minimized client"
       :params [:window :class :name]
       :execute (fn [params]
                  (each [_ c (ipairs (require-clients params true))]
                    (set c.minimized false)))}
      {:name :move_client_to_tag
       :description "Move a client to a tag. window/class/name match the client; tag is the destination tag name or index number"
       :params [:window :class :name :tag]
       :execute (fn [params]
                  (let [t (require-tag params.tag)]
                    (each [_ c (ipairs (require-clients params))]
                      (: c :move_to_tag t))))}
      {:name :create_tag
       :description "Create a new line (tag) at the end; name is optional"
       :params [:name :layout]
       :execute (fn [params]
                  ;; through vimado.liner (ADR 0015): it keeps the name (the
                  ;; title would overwrite t.name), the cap and vimado::lines
                  (let [s (awful.screen.focused)
                        layout (when params.layout (resolve-layout params.layout))
                        name (if (= params.name "") nil params.name)
                        t ((. (require :vimado.liner) :insert) s (+ (length s.tags) 1)
                           {:name name :layout layout})]
                    (when (not t)
                      (error "no line added: max_lines reached" 0))
                    t))}
      {:name :delete_tag
       :description "Delete a line (tag) that holds no window"
       :params [:name :index]
       :execute (fn [params]
                  (let [t (require-tag (or params.name params.index))]
                    ;; liner.delete refuses a line with windows and the
                    ;; screen's last line (awful's t:delete deletes that one
                    ;; when it is empty), and signals vimado::lines
                    (when (not ((. (require :vimado.liner) :delete) t))
                      (error (.. "cannot delete line " (tostring t.index)
                                 ": it holds windows or is the screen's last") 0))))}
      {:name :focus_tag
       :description "Switch to a tag"
       :params [:name :index]
       :execute (fn [params]
                  (: (require-tag (or params.name params.index)) :view_only))}
      {:name :spawn
       :description "Spawn a program"
       :params [:cmd]
       :execute (fn [params]
                  ;; awful.spawn returns an error string (not a pid) when exec fails
                  (when params.cmd
                    (let [r (awful.spawn params.cmd)]
                      (when (= (type r) :string)
                        (error (.. "spawn failed: " r) 0)))))}
      {:name :restart_awesome
       :description "Restart AwesomeWM"
       :params []
       :execute (fn [_] (awesome.restart))}
      {:name :set_layout
       :description "Set a tag's layout"
       :params [:tag :layout]
       :execute (fn [params]
                  (when (not params.layout)
                    (error "no layout specified" 0))
                  (awful.layout.set (resolve-layout params.layout)
                                    (require-tag params.tag)))}
      {:name :set_beautiful
       :description "Change a theme property at runtime (does not persist across restarts). key is the beautiful property name (e.g. border_color, border_width, bg_normal, fg_focus); value is the new value (e.g. #ff0000)"
       :params [:key :value]
       :execute (fn [params]
                  (when (and params.key (not= params.value nil))
                    (let [key params.key
                          ;; LLMs often send numbers as strings ("3")
                          value (if (= (type (. beautiful key)) :number)
                                    (or (tonumber params.value) params.value)
                                    params.value)]
                      (tset beautiful key value)
                      ;; borders are copied onto clients only on focus/manage
                      ;; signals, so re-apply them or the change looks ignored
                      (when (key:match "^border_")
                        (each [_ c (ipairs (client.get))]
                          (when beautiful.border_width
                            (set c.border_width beautiful.border_width))
                          (let [col (if (= client.focus c)
                                        beautiful.border_focus
                                        beautiful.border_normal)]
                            (when col (set c.border_color col))))))))}])

(fn M.descriptions []
  (icollect [_ a (ipairs M.registry)]
    {:name a.name :description a.description :params a.params}))

(fn M.find [name]
  (var found nil)
  (each [_ a (ipairs M.registry) :until found]
    (when (= a.name name)
      (set found a)))
  found)

M
