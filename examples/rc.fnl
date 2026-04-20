;; examples/rc.fnl — AwesomeWM config with fllowm integration
;; Source of truth. Compiled to examples/rc.lua via: make compile-fennel

(pcall require :luarocks.loader)

(local gears (require :gears))
(local awful (require :awful))
(require :awful.autofocus)
(local wibox (require :wibox))
(local beautiful (require :beautiful))
(local naughty (require :naughty))
(local menubar (require :menubar))
(local hotkeys-popup (require :awful.hotkeys_popup))
(require :awful.hotkeys_popup.keys)

(macro defkey [mods key cb desc group]
  `(awful.key ,mods ,key ,cb {:description ,desc :group ,group}))

(macro btn [n cb]
  `(awful.button [] ,n ,cb))

;; {{{ Error handling
(when awesome.startup_errors
  (naughty.notify {:preset naughty.config.presets.critical
                   :title "Oops, there were errors during startup!"
                   :text awesome.startup_errors}))

(do
  (var in-error false)
  (awesome.connect_signal :debug::error
    (fn [err]
      (when in-error (lua :return))
      (set in-error true)
      (naughty.notify {:preset naughty.config.presets.critical
                       :title "Oops, an error happened!"
                       :text (tostring err)})
      (set in-error false))))
;; }}}

;; {{{ Variable definitions
(local fllowm-theme (require :fllowm.theme))
(beautiful.init fllowm-theme.dark)

(global terminal "xterm")
(global editor (or (os.getenv :EDITOR) :nano))
(global editor_cmd (.. terminal " -e " editor))
(global modkey :Mod4)

(set awful.layout.layouts
     [awful.layout.suit.floating
      awful.layout.suit.tile
      awful.layout.suit.tile.left
      awful.layout.suit.tile.bottom
      awful.layout.suit.tile.top
      awful.layout.suit.fair
      awful.layout.suit.fair.horizontal
      awful.layout.suit.spiral
      awful.layout.suit.spiral.dwindle
      awful.layout.suit.max
      awful.layout.suit.max.fullscreen
      awful.layout.suit.magnifier
      awful.layout.suit.corner.nw])
;; }}}

;; {{{ Menu
(global myawesomemenu
  [[:hotkeys (fn [] (hotkeys-popup.show_help nil (awful.screen.focused)))]
   [:manual (.. terminal " -e man awesome")]
   ["edit config" (.. editor_cmd " " awesome.conffile)]
   [:restart awesome.restart]
   [:quit (fn [] (awesome.quit))]])

(global mymainmenu
  (awful.menu {:items [[:awesome myawesomemenu beautiful.awesome_icon]
                       ["open terminal" terminal]]}))

(global mylauncher
  (awful.widget.launcher {:image beautiful.awesome_icon
                          :menu mymainmenu}))

(set menubar.utils.terminal terminal)
;; }}}

(global mykeyboardlayout (awful.widget.keyboardlayout))

;; {{{ fllowm — natural-language WM control via Ollama
(local fllowm (require :fllowm))
(local fl (fllowm.setup
  {:keybinding [:Mod4 :g]
   :ollama {:host (or (os.getenv "OLLAMA_HOST") "127.0.0.1")
            :port (tonumber (or (os.getenv "OLLAMA_PORT") "11434"))
:model (or (os.getenv "OLLAMA_MODEL") "qwen2.5:3b")
             :api (or (os.getenv "LLM_API") "ollama")
             :timeout 30
             :history_limit 20}
   :widget {:type :simple
            ;; :prompt "ask> "      -- custom prompt string
            ;; :type :full          -- floating wibox chat panel
            ;; :width 600           -- full widget width  (default 600)
            ;; :height 400          -- full widget height (default 400)
            }
   :spec_path nil}))
;; }}}

;; {{{ Wibar
(global mytextclock (wibox.widget.textclock))

(local taglist-buttons
  (gears.table.join
    (btn 1 (fn [t] (: t :view_only)))
    (awful.button [modkey] 1 (fn [t]
                               (when client.focus
                                 (: client.focus :move_to_tag t))))
    (btn 3 awful.tag.viewtoggle)
    (awful.button [modkey] 3 (fn [t]
                               (when client.focus
                                 (: client.focus :toggle_tag t))))
    (btn 4 (fn [t] (awful.tag.viewnext t.screen)))
    (btn 5 (fn [t] (awful.tag.viewprev t.screen)))))

(local tasklist-buttons
  (gears.table.join
    (btn 1 (fn [c]
             (if (= c client.focus)
                 (set c.minimized true)
                 (: c :emit_signal :request::activate :tasklist {:raise true}))))
    (btn 3 (fn [] (awful.menu.client_list {:theme {:width 250}})))
    (btn 4 (fn [] (awful.client.focus.byidx 1)))
    (btn 5 (fn [] (awful.client.focus.byidx -1)))))

(fn set-wallpaper [s]
  (when beautiful.wallpaper
    (local wallpaper (if (= (type beautiful.wallpaper) :function)
                         (beautiful.wallpaper s)
                         beautiful.wallpaper))
    (gears.wallpaper.maximized wallpaper s true)))

(screen.connect_signal :property::geometry set-wallpaper)

(awful.screen.connect_for_each_screen
  (fn [s]
    (set-wallpaper s)
    (awful.tag ["1" "2" "3" "4" "5" "6" "7" "8" "9"]
               s (. awful.layout.layouts 1))
    (set s.mypromptbox (awful.widget.prompt))
    (set s.mylayoutbox (awful.widget.layoutbox s))
    (: s.mylayoutbox :buttons
       (gears.table.join
         (btn 1 (fn [] (awful.layout.inc 1)))
         (btn 3 (fn [] (awful.layout.inc -1)))
         (btn 4 (fn [] (awful.layout.inc 1)))
         (btn 5 (fn [] (awful.layout.inc -1)))))
    (set s.mytaglist
         (awful.widget.taglist {:screen s
                                :filter awful.widget.taglist.filter.all
                                :buttons taglist-buttons}))
    (set s.mytasklist
         (awful.widget.tasklist {:screen s
                                 :filter awful.widget.tasklist.filter.currenttags
                                 :buttons tasklist-buttons}))
    (set s.mywibox (awful.wibar {:position :top :screen s}))
    (: s.mywibox :setup
       {:layout wibox.layout.align.horizontal
        1 {:layout wibox.layout.fixed.horizontal
           1 mylauncher
           2 s.mytaglist
           3 s.mypromptbox
           4 (and fl fl.textbox)}
        2 s.mytasklist
        3 {:layout wibox.layout.fixed.horizontal
           1 mykeyboardlayout
           2 (wibox.widget.systray)
           3 mytextclock
           4 s.mylayoutbox}})))
;; }}}

;; {{{ Mouse bindings
(root.buttons
  (gears.table.join
    (btn 3 (fn [] (: mymainmenu :toggle)))
    (btn 4 awful.tag.viewnext)
    (btn 5 awful.tag.viewprev)))
;; }}}

;; {{{ Key bindings
(global globalkeys
  (gears.table.join
    (defkey [modkey] :s hotkeys-popup.show_help "show help" :awesome)
    (defkey [modkey] :Left awful.tag.viewprev "view previous" :tag)
    (defkey [modkey] :Right awful.tag.viewnext "view next" :tag)
    (defkey [modkey] :Escape awful.tag.history.restore "go back" :tag)
    (defkey [modkey] :j
      (fn [] (awful.client.focus.byidx 1))
      "focus next by index" :client)
    (defkey [modkey] :k
      (fn [] (awful.client.focus.byidx -1))
      "focus previous by index" :client)
    (defkey [modkey] :w
      (fn [] (: mymainmenu :show))
      "show main menu" :awesome)
    (defkey [modkey :Shift] :j
      (fn [] (awful.client.swap.byidx 1))
      "swap with next client by index" :client)
    (defkey [modkey :Shift] :k
      (fn [] (awful.client.swap.byidx -1))
      "swap with previous client by index" :client)
    (defkey [modkey :Control] :j
      (fn [] (awful.screen.focus_relative 1))
      "focus the next screen" :screen)
    (defkey [modkey :Control] :k
      (fn [] (awful.screen.focus_relative -1))
      "focus the previous screen" :screen)
    (defkey [modkey] :u awful.client.urgent.jumpto "jump to urgent client" :client)
    (defkey [modkey] :Tab
      (fn []
        (awful.client.focus.history.previous)
        (when client.focus (: client.focus :raise)))
      "go back" :client)
    (defkey [modkey] :Return
      (fn [] (awful.spawn terminal))
      "open a terminal" :launcher)
    (defkey [modkey :Control] :r awesome.restart "reload awesome" :awesome)
    (defkey [modkey :Shift] :q awesome.quit "quit awesome" :awesome)
    (defkey [modkey] :l
      (fn [] (awful.tag.incmwfact 0.05))
      "increase master width factor" :layout)
    (defkey [modkey] :h
      (fn [] (awful.tag.incmwfact -0.05))
      "decrease master width factor" :layout)
    (defkey [modkey :Shift] :h
      (fn [] (awful.tag.incnmaster 1 nil true))
      "increase the number of master clients" :layout)
    (defkey [modkey :Shift] :l
      (fn [] (awful.tag.incnmaster -1 nil true))
      "decrease the number of master clients" :layout)
    (defkey [modkey :Control] :h
      (fn [] (awful.tag.incncol 1 nil true))
      "increase the number of columns" :layout)
    (defkey [modkey :Control] :l
      (fn [] (awful.tag.incncol -1 nil true))
      "decrease the number of columns" :layout)
    (defkey [modkey] :space
      (fn [] (awful.layout.inc 1))
      "select next" :layout)
    (defkey [modkey :Shift] :space
      (fn [] (awful.layout.inc -1))
      "select previous" :layout)
    (defkey [modkey :Control] :n
      (fn []
        (local c (awful.client.restore))
        (when c
          (: c :emit_signal :request::activate :key.unminimize {:raise true})))
      "restore minimized" :client)
    (defkey [modkey] :r
      (fn [] (: (. (awful.screen.focused) :mypromptbox) :run))
      "run prompt" :launcher)
    (defkey [modkey] :x
      (fn []
        (awful.prompt.run
          {:prompt       "Run Lua code: "
           :textbox      (. (. (awful.screen.focused) :mypromptbox) :widget)
           :exe_callback awful.util.eval
           :history_path (.. (awful.util.get_cache_dir) "/history_eval")}))
      "lua execute prompt" :awesome)
    (defkey [modkey] :p
      (fn [] (menubar.show))
      "show the menubar" :launcher)))

(global clientkeys
  (gears.table.join
    (defkey [modkey] :f
      (fn [c]
        (set c.fullscreen (not c.fullscreen))
        (: c :raise))
      "toggle fullscreen" :client)
    (defkey [modkey :Shift] :c
      (fn [c] (: c :kill))
      "close" :client)
    (defkey [modkey :Control] :space
      awful.client.floating.toggle
      "toggle floating" :client)
    (defkey [modkey :Control] :Return
      (fn [c] (: c :swap (awful.client.getmaster)))
      "move to master" :client)
    (defkey [modkey] :o
      (fn [c] (: c :move_to_screen))
      "move to screen" :client)
    (defkey [modkey] :t
      (fn [c] (set c.ontop (not c.ontop)))
      "toggle keep on top" :client)
    (defkey [modkey] :n
      (fn [c] (set c.minimized true))
      "minimize" :client)
    (defkey [modkey] :m
      (fn [c]
        (set c.maximized (not c.maximized))
        (: c :raise))
      "(un)maximize" :client)
    (defkey [modkey :Control] :m
      (fn [c]
        (set c.maximized_vertical (not c.maximized_vertical))
        (: c :raise))
      "(un)maximize vertically" :client)
    (defkey [modkey :Shift] :m
      (fn [c]
        (set c.maximized_horizontal (not c.maximized_horizontal))
        (: c :raise))
      "(un)maximize horizontally" :client)))

(for [i 1 9]
  (set globalkeys
    (gears.table.join globalkeys
      (defkey [modkey] (.. "#" (+ i 9))
        (fn []
          (local screen (awful.screen.focused))
          (local tag (. screen.tags i))
          (when tag (: tag :view_only)))
        (.. "view tag #" i) :tag)
      (defkey [modkey :Control] (.. "#" (+ i 9))
        (fn []
          (local screen (awful.screen.focused))
          (local tag (. screen.tags i))
          (when tag (awful.tag.viewtoggle tag)))
        (.. "toggle tag #" i) :tag)
      (defkey [modkey :Shift] (.. "#" (+ i 9))
        (fn []
          (when client.focus
            (local tag (. client.focus.screen.tags i))
            (when tag (: client.focus :move_to_tag tag))))
        (.. "move focused client to tag #" i) :tag)
      (defkey [modkey :Control :Shift] (.. "#" (+ i 9))
        (fn []
          (when client.focus
            (local tag (. client.focus.screen.tags i))
            (when tag (: client.focus :toggle_tag tag))))
        (.. "toggle focused client on tag #" i) :tag))))

(global clientbuttons
  (gears.table.join
    (btn 1 (fn [c]
             (: c :emit_signal :request::activate :mouse_click {:raise true})))
    (awful.button [modkey] 1
      (fn [c]
        (: c :emit_signal :request::activate :mouse_click {:raise true})
        (awful.mouse.client.move c)))
    (awful.button [modkey] 3
      (fn [c]
        (: c :emit_signal :request::activate :mouse_click {:raise true})
        (awful.mouse.client.resize c)))))

(root.keys globalkeys)
;; }}}

;; {{{ Rules
(set awful.rules.rules
  [{:rule {}
    :properties {:border_width beautiful.border_width
                 :border_color beautiful.border_normal
                 :focus awful.client.focus.filter
                 :raise true
                 :keys clientkeys
                 :buttons clientbuttons
                 :screen awful.screen.preferred
                 :placement (+ awful.placement.no_overlap
                               awful.placement.no_offscreen)}}
   {:rule_any {:instance [:DTA :copyq :pinentry]
               :class [:Arandr :Blueman-manager :Gpick :Kruler :MessageWin
                       :Sxiv "Tor Browser" :Wpa_gui :veromix :xtightvncviewer]
               :name ["Event Tester"]
               :role [:AlarmWindow :ConfigManager :pop-up]}
    :properties {:floating true}}
   {:rule_any {:type [:normal :dialog]}
    :properties {:titlebars_enabled true}}])
;; }}}

;; {{{ Signals
(client.connect_signal :manage
  (fn [c]
    (when (and awesome.startup
               (not c.size_hints.user_position)
               (not c.size_hints.program_position))
      (awful.placement.no_offscreen c))))

(client.connect_signal :request::titlebars
  (fn [c]
    (local buttons
      (gears.table.join
        (btn 1 (fn []
                 (: c :emit_signal :request::activate :titlebar {:raise true})
                 (awful.mouse.client.move c)))
        (btn 3 (fn []
                 (: c :emit_signal :request::activate :titlebar {:raise true})
                 (awful.mouse.client.resize c)))))
    (: (awful.titlebar c) :setup
       {:layout wibox.layout.align.horizontal
        1 {:layout wibox.layout.fixed.horizontal
           :buttons buttons
           1 (awful.titlebar.widget.iconwidget c)}
        2 {:layout wibox.layout.flex.horizontal
           :buttons buttons
           1 {:align :center
              :widget (awful.titlebar.widget.titlewidget c)}}
        3 {:layout (wibox.layout.fixed.horizontal)
           1 (awful.titlebar.widget.floatingbutton c)
           2 (awful.titlebar.widget.maximizedbutton c)
           3 (awful.titlebar.widget.stickybutton c)
           4 (awful.titlebar.widget.ontopbutton c)
           5 (awful.titlebar.widget.closebutton c)}})))

(client.connect_signal :mouse::enter
  (fn [c]
    (: c :emit_signal :request::activate :mouse_enter {:raise false})))

(client.connect_signal :focus
  (fn [c] (set c.border_color beautiful.border_focus)))

(client.connect_signal :unfocus
  (fn [c] (set c.border_color beautiful.border_normal)))
;; }}}
