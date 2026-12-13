;; src/vimado/ai/widget.fnl
(local wibox (require :wibox))
(import-macros {: push!} :vimado.ai.macros)
(local awful (require :awful))
(local gears (require :gears))

(local M {})

(fn colors []
  (let [beautiful (require :beautiful)]
    (when (or (= beautiful.bg_normal nil) (= beautiful.bg_focus nil))
      (gears.debug.print_warning
        "vimado AI: beautiful not fully initialized — widget colors will use Nahui fallbacks"))
    {:bg           (or beautiful.bg_normal     "#1A1D21")
     ;; fg_normal: text on bg_normal; fg_focus is text on bg_focus, and vimado's
     ;; themes invert it, so it matched bg and hid every message (#383)
     :fg           (or beautiful.fg_normal     "#F2EEE6")
     :fg3          (or beautiful.fg_normal     "#7A7870")
     :user_fg      (or beautiful.bg_focus      "#F5A524")
     :assistant_fg (or beautiful.fg_normal     "#B4B0A8")
     :error_fg     (or beautiful.border_urgent "#E26D6D")
     :border       (or beautiful.border_focus  "#F5A524")
     :code_bg      (or beautiful.bg_minimize   "#141619")
     :ai           (or beautiful.ai
                       {:fg            "#B488E8"
                        :hover         "#C9A4F5"
                        :ready         "#5CC2B3"
                        :soft          "rgba(180,136,232,0.12)"
                        :surface       "rgba(180,136,232,0.06)"
                        :border        "rgba(180,136,232,0.22)"
                        :thinking      "#B488E8"
                        :thinking_soft "rgba(180,136,232,0.14)"
                        :ready_soft    "rgba(92,194,179,0.14)"
                        :tag_colors    ["#F5A524" "#5CC2B3" "#B488E8" "#D98BA8" "#B8CC6E" "#6BA7C8"]})}))

(fn set-source [cr color]
  (let [(rh gh bh) (: color :match "^#(%x%x)(%x%x)(%x%x)$")]
    (if rh
        (: cr :set_source_rgb (/ (tonumber rh 16) 255)
                               (/ (tonumber gh 16) 255)
                               (/ (tonumber bh 16) 255))
        (let [(rv gv bv av) (: color :match "rgba%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*([%.%d]+)%s*%)")]
          (if rv
              (: cr :set_source_rgba (/ (tonumber rv) 255)
                                      (/ (tonumber gv) 255)
                                      (/ (tonumber bv) 255)
                                      (tonumber av))
              (: cr :set_source_rgb 0 0 0))))))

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

(fn make-avatar [C role]
  (let [avatar (wibox.widget.base.make_widget)]
    (fn avatar.draw [_ _context cr w h]
      (let [cx (/ w 2)
            cy (/ h 2)]
        (if (= role :user)
            (do
              (: cr :arc cx cy 9 0 (* 2 math.pi))
              (set-source cr C.user_fg)
              (: cr :fill)
              (set-source cr C.code_bg)
              (: cr :select_font_face "sans-serif" 0 1)
              (: cr :set_font_size 10)
              (: cr :move_to (- cx 3.5) (+ cy 4))
              (: cr :show_text "U"))
            (= role :assistant)
            (do
              (: cr :arc cx cy 9 0 (* 2 math.pi))
              (set-source cr (or (. C :ai :soft) "rgba(180,136,232,0.12)"))
              (: cr :fill_preserve)
              (set-source cr (or (. C :ai :fg) "#B488E8"))
              (: cr :set_line_width 1)
              (: cr :stroke)
              (set-source cr (or (. C :ai :fg) "#B488E8"))
              (: cr :move_to cx       (- cy 4))
              (: cr :line_to (+ cx 1.5) (- cy 1.5))
              (: cr :line_to (+ cx 4)   cy)
              (: cr :line_to (+ cx 1.5) (+ cy 1.5))
              (: cr :line_to cx        (+ cy 4))
              (: cr :line_to (- cx 1.5) (+ cy 1.5))
              (: cr :line_to (- cx 4)   cy)
              (: cr :line_to (- cx 1.5) (- cy 1.5))
              (: cr :close_path)
              (: cr :fill))
            (do
              (: cr :arc cx cy 9 0 (* 2 math.pi))
              (set-source cr C.error_fg)
              (: cr :fill)))))
    (fn avatar.fit [_ _ _ _] (values 20 20))
    avatar))

(fn make-message-widget [C role text]
  (if (= role :code)
      (let [label (wibox.widget.textbox)]
        (set label.wrap :word)
        (: label :set_markup
           (.. "<span font_desc=\"monospace 9\" background=\"" C.code_bg "\">"
               (escape-text text) "</span>"))
        (wibox.container.margin label 4 4 2 2))
      (let [row    (wibox.layout.fixed.horizontal)
            avatar (make-avatar C role)
            label  (wibox.widget.textbox)]
        (set label.wrap :word)
        (if (= role :user)
            (: label :set_markup (escape-text text))
            (= role :assistant)
            (: label :set_markup (escape-text text))
            (= role :error)
            (: label :set_markup (markup C.error_fg (tostring text)))
            (: label :set_text (tostring text)))
        (: row :add (wibox.container.margin avatar 4 4 2 2))
        (: row :add (wibox.container.margin label 0 4 2 2))
        row)))

(fn M.create [cfg]
  (local C (colors))
  (local instance {})
  (set instance._messages      [])
  (set instance._scroll_offset 0)
  (set instance._visible       false)
  (set instance._loading       false)
  (set instance._confirming    false)
  (set instance._tags [])
  (var think-timer nil)
  (var dot-frame   1)
  (local dot-frames [".  " ".. " "..."])

  (local chat-layout (wibox.layout.fixed.vertical))
  (local chat-area
    (wibox.container.constraint
      (wibox.container.margin chat-layout 4 4 4 4)
      :exact cfg.widget.width (- cfg.widget.height 60)))

  (local prompt-box (wibox.widget.textbox))
  (local input-area (wibox.container.margin prompt-box 6 6 4 4))
  ;; awesome 4.3's separator fits to all it is offered: in a fixed.vertical it
  ;; takes the remaining height and squeezes the chat body to 0 px (#383)
  (fn hrule []
    (wibox.widget {:widget        wibox.widget.separator
                   :orientation   :horizontal
                   :forced_height 1}))
  (local sep (hrule))

  (local status-dot (wibox.widget.base.make_widget))
  (set status-dot._color (or (. C :ai :ready) "#5CC2B3"))
  (fn status-dot.draw [self _context cr w h]
    (: cr :arc (/ w 2) (/ h 2) 4 0 (* 2 math.pi))
    (set-source cr self._color)
    (: cr :fill))
  (fn status-dot.fit [_ _ _ _] (values 8 8))

  (local sparkle-label (wibox.widget.textbox))
  (: sparkle-label :set_markup
    (string.format "<span foreground='%s'>\u{2726}</span>" (or (. C :ai :fg) "#B488E8")))

  (local title-label (wibox.widget.textbox))
  (: title-label :set_text "vimado AI")

  (local hint-label (wibox.widget.textbox))
  (local kb-text (.. (tostring (or (. cfg.keybinding 1) "Mod4"))
                     "+"
                     (tostring (or (. cfg.keybinding 2) "g"))))
  (fn render-hint [state]
    (: hint-label :set_markup
      (string.format "<span font_desc='monospace 9' foreground='%s'>%s \u{00b7} %s</span>"
        (or C.fg3 "#7A7870") kb-text state)))
  (render-hint "ready")

  (local close-btn (wibox.widget.textbox))
  (: close-btn :set_text "\u{00d7}")

  (local header-left (wibox.layout.fixed.horizontal))
  (: header-left :add (wibox.container.margin status-dot 8 4 3 3))
  (: header-left :add (wibox.container.margin sparkle-label 0 4 0 0))
  (: header-left :add title-label)

  (local header-right (wibox.layout.fixed.horizontal))
  (: header-right :add (wibox.container.margin hint-label 0 8 0 0))
  (: header-right :add (wibox.container.margin close-btn 0 8 0 0))

  (local header-bar (wibox.layout.align.horizontal))
  (: header-bar :set_first  (wibox.container.margin header-left  0 0 4 4))
  (: header-bar :set_third  (wibox.container.margin header-right 0 0 4 4))

  (close-btn:connect_signal "button::press"
    (fn [_ _ _ btn]
      (when (= btn 1) (: instance :hide))))

  (local thinking-dots-label (wibox.widget.textbox))
  (: thinking-dots-label :set_text ". ")

  (local thinking-text (wibox.widget.textbox))
  (: thinking-text :set_markup
    (markup (or (. C :ai :fg) "#B488E8") "thinking..."))

  (local thinking-row
    (wibox.container.margin
      (let [row (wibox.layout.fixed.horizontal)]
        (: row :add thinking-dots-label)
        (: row :add (wibox.container.margin thinking-text 4 0 0 0))
        row)
      4 4 2 2))

  (local tag-strip (wibox.layout.fixed.horizontal))

  (local root-layout (wibox.layout.fixed.vertical))
  (: root-layout :add header-bar)
  (: root-layout :add (hrule))
  (: root-layout :add chat-area)
  (: root-layout :add tag-strip)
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
        (: chat-layout :add thinking-row))))

  (fn instance.add_message [self role text]
    (push! self._messages {:role role :text text})
    (set self._scroll_offset 0)
    (rebuild-chat))

  (fn instance.set_thinking [self enabled]
    (set self._loading enabled)
    (awesome.emit_signal "vimado::ai_thinking" enabled)
    (if enabled
        (do
          (render-hint "thinking")
          (set status-dot._color (or (. C :ai :fg) "#B488E8"))
          (status-dot:emit_signal "widget::redraw_needed")
          (set self._wibox.border_color (or (. C :ai :border) C.border))
          (set dot-frame 1)
          (: thinking-dots-label :set_text ".  ")
          (when think-timer (think-timer:stop) (set think-timer nil))
          ;; manga holds the dots still ("thinking..." says it); nahui bounces them
          (if (not= (. C :ai :animate) false)
              (set think-timer
                (gears.timer
                  {:timeout   0.4
                   :call_now  false
                   :autostart true
                   :callback  (fn []
                                (set dot-frame (+ (% dot-frame 3) 1))
                                (: thinking-dots-label :set_text
                                  (. dot-frames dot-frame)))}))
              (: thinking-dots-label :set_text "...")))
        (do
          (when think-timer (think-timer:stop))
          (set think-timer nil)
          (render-hint "ready")
          (set status-dot._color (or (. C :ai :ready) "#5CC2B3"))
          (status-dot:emit_signal "widget::redraw_needed")
          (set self._wibox.border_color C.border)))
    (rebuild-chat))

  (fn instance.set_loading [self is-loading]
    (: self :set_thinking is-loading))

  (fn instance.set_tags [self tag-list]
    (set self._tags (or tag-list []))
    (: tag-strip :reset)
    (when (and tag-list (> (# tag-list) 0))
      (let [lbl (wibox.widget.textbox)]
        (: lbl :set_markup
          (string.format
            "<span font_size='9000' letter_spacing='500' foreground='%s'>auto-tags</span>"
            (or (. C :ai :surface) "#4B4A46")))
        (: tag-strip :add (wibox.container.margin lbl 8 8 2 2)))
      (each [_ tag (ipairs tag-list)]
        (let [chip  (wibox.layout.fixed.horizontal)
              d     (wibox.widget.base.make_widget)
              color (or (and (. C :ai :tag_colors) (. (. C :ai :tag_colors) tag.color))
                        "#F5A524")]
          (fn d.draw [_ _context cr w h]
            (: cr :arc (/ w 2) (/ h 2) 2.5 0 (* 2 math.pi))
            (set-source cr color)
            (: cr :fill))
          (fn d.fit [_ _ _ _] (values 5 5))
          (: chip :add (wibox.container.margin d 4 2 0 0))
          (let [txt (wibox.widget.textbox)]
            (: txt :set_text (string.format "%d \u{00b7} %s" tag.n tag.name))
            (: chip :add txt))
          (when tag.ai_managed
            (let [badge (wibox.widget.textbox)]
              (: badge :set_markup (markup (or (. C :ai :fg) "#B488E8") " \u{2726}"))
              (: chip :add badge)))
          (: tag-strip :add (wibox.container.margin chip 4 4 2 2))))))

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

  (fn default-prompt [self]
    (or (and self._cfg self._cfg.widget self._cfg.widget.prompt)
        (string.format "<span foreground='%s'>\u{2726}</span> "
          (or (. C :ai :fg) "#B488E8"))))

  (fn instance._start_prompt [self]
    (if self._confirming
        (let [submitted [false]]
          (awful.prompt.run
            {:prompt       "[y/n] "
             :textbox      self._prompt_box
             :history_path nil
             :exe_callback  (fn [input]
                              (tset submitted 1 true)
                              (let [cbs self._confirm_cb]
                                (set self._confirming false)
                                (set self._confirm_cb nil)
                                (if (or (= (: input :lower) "y")
                                        (= (: input :lower) "yes"))
                                    (when (and cbs cbs.yes) (cbs.yes))
                                    (when (and cbs cbs.no)  (cbs.no)))
                                (: self :_start_prompt)))
             :done_callback (fn []
                              (when (not (. submitted 1))
                                (let [cbs self._confirm_cb]
                                  (set self._confirming false)
                                  (set self._confirm_cb nil)
                                  (when (and cbs cbs.no) (cbs.no))
                                  (: self :_start_prompt))))}))
        (let [submitted [false]
              max-scroll (fn []
                           (math.max 0 (- (# instance._messages) VISIBLE_LINES)))]
          (awful.prompt.run
            {:prompt       (default-prompt self)
             :textbox      self._prompt_box
             :history_path (.. (gears.filesystem.get_xdg_data_home) "/vimado/ai-prompt-history")
             :exe_callback  (fn [input]
                              (tset submitted 1 true)
                              (if (or (= input nil) (: input :match "^%s*$"))
                                  (: self :_start_prompt)
                                  (= (: input :lower) "/clear")
                                  (do (self._on_clear_cb) (: self :_start_prompt))
                                  (do (self._on_input_cb input) (: self :_start_prompt))))
             :done_callback (fn []
                              (when (not (. submitted 1)) (: self :hide)))
             :keypressed_callback (fn [_mod key _event]
                                  (if (= key :Escape) (: self :hide)
                                      (= key :Prior)
                                      (do
                                        (set instance._scroll_offset
                                             (math.min (max-scroll)
                                                       (+ instance._scroll_offset 5)))
                                        (rebuild-chat))
                                      (= key :Next)
                                      (do
                                        (set instance._scroll_offset
                                             (math.max 0 (- instance._scroll_offset 5)))
                                        (rebuild-chat))))}))))

  (set instance._on_input_cb (fn [_input] nil))
  (set instance._on_clear_cb (fn [] nil))

  instance)

(set M._colors colors)

M
