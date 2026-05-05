;; src/fllowm/actions.fnl
(local M {})
(local awful (require :awful))
(local beautiful (require :beautiful))

(fn find-clients [params]
  (if params.window
      (icollect [_ c (ipairs (client.get))]
        (when (= c.window params.window) c))
      (or params.class params.name)
      (icollect [_ c (ipairs (client.get))]
        (if (and params.class (= c.class params.class))
            c
            (and params.name (= c.name params.name))
            c))
      ;; no matcher specified - return all clients
      (icollect [_ c (ipairs (client.get))] c)))

(fn find-tag [name-or-index]
  (let [s (awful.screen.focused)]
    (if (= (type name-or-index) :number)
        (. s.tags name-or-index)
        (let [t (awful.tag.find_by_name s (tostring name-or-index))]
          (if t
              t
              (let [idx (tonumber name-or-index)]
                (and idx (. s.tags idx))))))))

(fn resolve-layout [name]
  (let [suit awful.layout.suit
        layout-map {:tile suit.tile
                    :floating suit.floating
                    :max suit.max
                    :spiral suit.spiral
                    :fair suit.fair}]
    (or (. layout-map (: name :lower)) suit.tile)))

(set M.registry
     [{:name :close_client
       :description "Close matching client(s)"
       :params [:window :class :name]
       :execute (fn [params]
                  (each [_ c (ipairs (find-clients params))]
                    (: c :kill)))}
      {:name :focus_client
       :description "Focus a client"
       :params [:window :class :name]
       :execute (fn [params]
                  (let [cs (find-clients params)
                        c1 (. cs 1)]
                    (when c1
                      (set client.focus c1)
                      (: c1 :raise))))}
      {:name :minimize_client
       :description "Minimize client(s)"
       :params [:window :class :name]
       :execute (fn [params]
                  (each [_ c (ipairs (find-clients params))]
                    (set c.minimized true)))}
      {:name :unminimize_client
       :description "Restore (unminimize) minimized client(s). Use window/class/name to match; omit all to restore every minimized client"
       :params [:window :class :name]
       :execute (fn [params]
                  (each [_ c (ipairs (find-clients params))]
                    (set c.minimized false)))}
      {:name :move_client_to_tag
       :description "Move a client to a tag. window/class/name match the client; tag is the destination tag name or index number"
       :params [:window :class :name :tag]
       :execute (fn [params]
                  (let [t (find-tag params.tag)]
                    (when t
                      (each [_ c (ipairs (find-clients params))]
                        (: c :move_to_tag t)))))}
      {:name :create_tag
       :description "Create a new tag"
       :params [:name :layout]
       :execute (fn [params]
                  (awful.tag.add params.name
                    {:screen (awful.screen.focused)
                     :layout (if params.layout
                                 (resolve-layout params.layout)
                                 awful.layout.suit.tile)}))}
      {:name :delete_tag
       :description "Delete a tag"
       :params [:name :index]
       :execute (fn [params]
                  (let [t (find-tag (or params.name params.index))]
                    (when t (awful.tag.delete t))))}
      {:name :focus_tag
       :description "Switch to a tag"
       :params [:name :index]
       :execute (fn [params]
                  (let [t (find-tag (or params.name params.index))]
                    (when t (awful.tag.viewonly t))))}
      {:name :spawn
       :description "Spawn a program"
       :params [:cmd]
       :execute (fn [params]
                  (when params.cmd (awful.spawn params.cmd)))}
      {:name :restart_awesome
       :description "Restart AwesomeWM"
       :params []
       :execute (fn [_] (awesome.restart))}
      {:name :set_layout
       :description "Set a tag's layout"
       :params [:tag :layout]
       :execute (fn [params]
                  (let [t (find-tag params.tag)]
                    (when (and t params.layout)
                      (awful.layout.set (resolve-layout params.layout) t))))}
      {:name :set_beautiful
       :description "Change a theme property at runtime (does not persist across restarts). key is the beautiful property name (e.g. border_color, border_width, bg_normal, fg_focus); value is the new value (e.g. #ff0000)"
       :params [:key :value]
       :execute (fn [params]
                  (when (and params.key (not= params.value nil))
                    (tset beautiful params.key params.value)))}])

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
