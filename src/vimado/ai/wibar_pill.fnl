;; src/vimado/ai/wibar_pill.fnl
(local wibox (require :wibox))
(local gears  (require :gears))
(local compat (require :vimado.compat))
(local draw   (require :vimado.draw))

(local M {})

(fn M.create [widget-instance theme-ai]
  (local ai (or theme-ai
                {:fg      "#B488E8"
                 :ready   "#5CC2B3"
                 :surface "#22262B"}))
  ;; manga holds the pulse still and says it in words; only nahui animates
  (local animate (not= ai.animate false))

  (local ready (or ai.ready "#5CC2B3"))
  (local think (or ai.wibar_dot ai.fg "#B488E8"))
  (local pulse (or ai.wibar_pulse ai.fg "#B488E8"))

  ;; a vimado/draw dot (#396): its colour is the state, ready or the pulse's
  (local dot (draw.dot {:name "vimado.ai.pill" :size 5 :color ready}))
  (var pulse-timer nil)

  (local sparkle (wibox.widget.textbox))
  (: sparkle :set_markup
    (string.format "<span foreground='%s'>\u{2726}</span>" (or ai.fg "#B488E8")))

  (local label (wibox.widget.textbox))
  (var hovered false)
  (var label-text "vimado AI")
  ;; the word is wibar_fg on the bar: ai ink on the pale manga bar is 1.8-3.2:1
  ;; (spec/theme_ai_spec.lua). The sparkle and dot carry the ai ink.
  (fn label-markup [text]
    (string.format "<span font_desc='monospace 11' foreground='%s'%s>%s</span>"
      (or ai.wibar_fg "#F2EEE6")
      (if hovered (.. " underline='single' underline_color='" (or ai.fg "#B488E8") "'") "")
      text))
  (fn set-label [text]
    (set label-text text)
    (: label :set_markup (label-markup text)))
  (set-label "vimado AI")
  ;; reserve the wider label's width so the right-hand wibar block does not
  ;; jitter when manga swaps in the words
  (let [probe (wibox.widget.textbox)]
    (var widest 0)
    (each [_ text (ipairs ["vimado AI" "vimado AI thinking"])]
      (: probe :set_markup (label-markup text))
      (let [(w _) (compat.preferred_size probe (. screen 1))]
        (set widest (math.max widest w))))
    (set label.forced_width widest))

  (local inner (wibox.layout.fixed.horizontal))
  ;; place centres it on somewm too, where Clay sets an image at the top
  (: inner :add (wibox.container.margin (wibox.container.place dot) 0 4 0 0))
  (: inner :add (wibox.container.margin sparkle 0 4 0 0))
  (: inner :add label)

  (local pill (wibox.container.background
                (wibox.container.margin inner 10 10 0 0)))

  ;; hover is an ai-ink underline: ai_surface/ai_soft are dark on the pale
  ;; manga bar and would hide the wibar_fg label
  (pill:connect_signal "mouse::enter"
    (fn [] (set hovered true) (set-label label-text)))
  (pill:connect_signal "mouse::leave"
    (fn [] (set hovered false) (set-label label-text)))

  (pill:connect_signal "button::press"
    (fn [_ _ _ btn]
      (when (and (= btn 1) widget-instance)
        (: widget-instance :toggle))))

  (fn stop-pulse []
    (when pulse-timer (pulse-timer:stop))
    (set pulse-timer nil))

  (fn pill.set_thinking [_ enabled]
    (stop-pulse)
    (set dot.color (if enabled think ready))
    (set-label (if (and enabled (not animate)) "vimado AI thinking" "vimado AI"))
    (when (and enabled animate)
      (set pulse-timer
        (gears.timer
          {:timeout   0.7
           :call_now  false
           :autostart true
           :callback  (fn []
                        (set dot.color (if (= dot.color think) pulse think)))}))))

  ;; the chat announces its state on the bus so every screen's pill follows
  (fn on-thinking [enabled] (: pill :set_thinking enabled))
  (awesome.connect_signal "vimado::ai_thinking" on-thinking)
  (fn pill.destroy [_]
    (awesome.disconnect_signal "vimado::ai_thinking" on-thinking)
    (stop-pulse))

  ;; a pill mounted mid-request (new screen, wibar rebuilt after RandR)
  ;; starts in the chat's current state, not "ready"
  (when (and widget-instance widget-instance._loading)
    (: pill :set_thinking true))

  pill)

;; An empty slot for the wibar's right group. Fills with a pill once the chat
;; exists (wibar.setup runs before vimado.ai.setup). undo gets the cleanup, run
;; when the screen is removed.
(fn M.slot [undo]
  (local slot (wibox.layout.fixed.horizontal))
  (local pills [])
  (fn mount [chat]
    (when (= (length pills) 0)
      (let [beautiful (require :beautiful)
            pill (M.create chat beautiful.ai)]
        (table.insert pills pill)
        (: slot :add pill)
        (awesome.disconnect_signal "vimado::ai_ready" mount))))
  (let [loaded (. package.loaded :vimado.ai)]
    (if (and loaded loaded._chat)
        (mount loaded._chat)
        (awesome.connect_signal "vimado::ai_ready" mount)))
  (table.insert undo
    (fn []
      (awesome.disconnect_signal "vimado::ai_ready" mount)
      (each [_ p (ipairs pills)] (: p :destroy))))
  slot)

M
