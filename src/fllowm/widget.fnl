;; src/fllowm/widget.fnl
(local wibox (require :wibox))
(import-macros {: push!} :fllowm.macros)
(local awful (require :awful))
(local gears (require :gears))

(local M {})

(fn colors []
  (let [beautiful (require :beautiful)]
    (when (or (= beautiful.bg_normal nil) (= beautiful.bg_focus nil))
      (gears.debug.print_warning
        "fllowm: beautiful not fully initialized — widget colors will use Nahui fallbacks"))
    {:bg           (or beautiful.bg_normal     "#141619")
     :fg           (or beautiful.fg_focus      "#F2EEE6")
     :user_fg      (or beautiful.bg_focus      "#F5A524")
     :assistant_fg (or beautiful.fg_normal     "#B4B0A8")
     :error_fg     (or beautiful.border_urgent "#E26D6D")
     :border       (or beautiful.border_focus  "#F5A524")
     :code_bg      (or beautiful.bg_minimize   "#0E1012")}))

(fn markup [color text]
  (let [escaped (-> (tostring text)
                    (: :gsub "&" "&amp;")
                    (: :gsub "<" "&lt;")
                    (: :gsub ">" "&gt;"))]
    (string.format "<span foreground=\"%s\">%s</span>" color escaped)))

(fn escape-text [text]
  (-> (tostring text)
      (: :gsub "&" "&amp;")
      (: :gsub "<" "&lt;")
      (: :gsub ">" "&gt;")))

(fn make-message-widget [C role text]
  (let [label (wibox.widget.textbox)]
    (when (= role :prompt)
      (: label :set_text "> "))
    (set label.wrap :word)
    (if (= role :user)
        (: label :set_markup (.. (markup C.user_fg "You: ") (escape-text text)))
        (= role :assistant)
        (: label :set_markup (.. (markup C.assistant_fg "fllowm: ") (escape-text text)))
        (= role :error)
        (: label :set_markup (markup C.error_fg (.. "Error: " (tostring text))))
        (= role :code)
        (: label :set_markup
           (.. "<span font_desc=\"monospace 9\" background=\"" C.code_bg "\">"
               (escape-text text) "</span>"))
        (: label :set_text (tostring text)))
    (wibox.container.margin label 4 4 2 2)))

(fn M.create [cfg]
  (local C (colors))
  (local instance {})
  (set instance._messages      [])
  (set instance._scroll_offset 0)
  (set instance._visible       false)
  (set instance._loading       false)
  (set instance._confirming    false)

  (local chat-layout (wibox.layout.fixed.vertical))
  (local chat-area
    (wibox.container.constraint
      (wibox.container.margin chat-layout 4 4 4 4)
      :exact cfg.widget.width (- cfg.widget.height 60)))

  (local prompt-box (wibox.widget.textbox))
  (: prompt-box :set_text "> ")
  (local input-area (wibox.container.margin prompt-box 6 6 4 4))
  (local sep (wibox.widget.separator))

  (local title-label (wibox.widget.textbox))
  (: title-label :set_markup (markup C.user_fg "fllowm"))
  (local title-bar (wibox.container.margin title-label 8 8 4 4))

  (local root-layout (wibox.layout.fixed.vertical))
  (: root-layout :add title-bar)
  (: root-layout :add (wibox.widget.separator))
  (: root-layout :add chat-area)
  (: root-layout :add sep)
  (: root-layout :add input-area)

  (local s (awful.screen.focused))
  (let [sw s.geometry.width
        sh s.geometry.height
        ww cfg.widget.width
        wh cfg.widget.height
        wb (wibox {:x            (math.floor (/ (- sw ww) 2))
                   :y            (math.floor (/ (- sh wh) 2))
                   :width        ww
                   :height       wh
                   :visible      false
                   :ontop        true
                   :type         :dialog
                   :bg           C.bg
                   :fg           C.fg
                   :border_width 2
                   :border_color C.border})]
    (: wb :set_widget root-layout)
    (set instance._wibox       wb)
    (set instance._chat_layout chat-layout)
    (set instance._prompt_box  prompt-box)
    (set instance._cfg         cfg))

  (local VISIBLE_LINES 15)

  (fn rebuild-chat []
    (: chat-layout :reset)
    (let [msgs  instance._messages
          start (math.max 1 (+ (- (# msgs) VISIBLE_LINES instance._scroll_offset) 1))]
      (for [i start (# msgs)]
        (: chat-layout :add (make-message-widget C (. msgs i :role) (. msgs i :text))))
      (when instance._loading
        (: chat-layout :add (make-message-widget C :assistant "…")))))

  (fn instance.add_message [self role text]
    (push! self._messages {:role role :text text})
    (set self._scroll_offset 0)
    (rebuild-chat))

  (fn instance.set_loading [self is-loading]
    (set self._loading is-loading)
    (rebuild-chat))

  (fn instance.clear [self]
    (set self._messages      [])
    (set self._scroll_offset 0)
    (rebuild-chat))

  (fn instance.show [self]
    (set self._wibox.visible true)
    (set self._visible       true)
    (: self :_start_prompt))

  (fn instance.hide [self]
    (set self._wibox.visible false)
    (set self._visible       false))

  (fn instance.toggle [self]
    (if self._visible (: self :hide) (: self :show)))

  (fn instance.prompt_confirm [self question on-yes on-no]
    (: self :add_message :assistant (.. question "  [y/n]"))
    (set self._confirming true)
    (set self._confirm_cb {:yes on-yes :no on-no})
    (: self :_start_prompt))

  (fn instance._start_prompt [self]
    (if self._confirming
        (awful.prompt.run
          {:prompt       (or (and self._cfg self._cfg.widget self._cfg.widget.prompt) "> ")
           :textbox      self._prompt_box
           :history_path nil
           :exe_callback  (fn [input]
                            (let [cbs self._confirm_cb]
                              (set self._confirming false)
                              (set self._confirm_cb nil)
                              (if (or (= (: input :lower) "y")
                                      (= (: input :lower) "yes"))
                                  (when (and cbs cbs.yes) (cbs.yes))
                                  (when (and cbs cbs.no)  (cbs.no)))
                              (: self :_start_prompt)))
           :done_callback (fn [] (: self :hide))
           :keypressed_callback (fn [_mod key]
                                  (when (= key :Escape) (: self :hide)))})
        (awful.prompt.run
          {:prompt       (or (and self._cfg self._cfg.widget self._cfg.widget.prompt) "> ")
           :textbox      self._prompt_box
           :history_path (.. (gears.filesystem.get_xdg_data_home) "/fllowm/prompt-history")
           :exe_callback  (fn [input]
                            (if (or (= input nil) (: input :match "^%s*$"))
                                (: self :_start_prompt)
                                (= (: input :lower) "/clear")
                                (do (self._on_clear_cb))
                                (self._on_input_cb input)))
           :done_callback (fn [] (: self :hide))
           :keypressed_callback (fn [_mod key _event]
                                  (when (= key :Escape) (: self :hide))
                                  (if (= key :Prior)
                                      (do
                                        (set instance._scroll_offset
                                             (+ instance._scroll_offset 5))
                                        (rebuild-chat))
                                      (= key :Next)
                                      (do
                                        (set instance._scroll_offset
                                             (math.max 0 (- instance._scroll_offset 5)))
                                        (rebuild-chat))))})))

  (set instance._on_input_cb (fn [_input] nil))
  (set instance._on_clear_cb (fn [] nil))

  instance)

(set M._colors colors)

M
