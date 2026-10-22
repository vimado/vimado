;; src/vimado/ai/wibar_pill.fnl
(local wibox (require :wibox))
(local gears  (require :gears))

(local M {})

(fn parse-hex [color]
  (let [(rh gh bh) (: (or color "") :match "^#(%x%x)(%x%x)(%x%x)$")]
    (if rh
        {:r (/ (tonumber rh 16) 255)
         :g (/ (tonumber gh 16) 255)
         :b (/ (tonumber bh 16) 255)}
        {:r 0.706 :g 0.533 :b 0.910})))

(fn M.create [widget-instance theme-ai]
  (local ai (or theme-ai
                {:fg      "#B488E8"
                 :ready   "#5CC2B3"
                 :surface "#22262B"}))

  (local ready-rgb (parse-hex (or ai.ready "#5CC2B3")))
  (local think-rgb (parse-hex (or ai.fg    "#B488E8")))

  (local dot (wibox.widget.base.make_widget))
  (var thinking   false)
  (var pulse-on   true)
  (var pulse-timer nil)

  (fn dot.draw [_ _context cr w h]
    (: cr :arc (/ w 2) (/ h 2) 2.5 0 (* 2 math.pi))
    (if thinking
        (if pulse-on
            (: cr :set_source_rgb think-rgb.r think-rgb.g think-rgb.b)
            (: cr :set_source_rgba think-rgb.r think-rgb.g think-rgb.b 0.4))
        (: cr :set_source_rgb ready-rgb.r ready-rgb.g ready-rgb.b))
    (: cr :fill))

  (fn dot.fit [_ _ _ _] (values 5 5))

  (local sparkle (wibox.widget.textbox))
  (: sparkle :set_markup
    (string.format "<span foreground='%s'>\u{2726}</span>" (or ai.fg "#B488E8")))

  (local label (wibox.widget.textbox))
  (: label :set_markup
    (string.format "<span font_desc='monospace 11' foreground='%s'>vimado AI</span>"
      (or ai.fg "#B488E8")))

  (local inner (wibox.layout.fixed.horizontal))
  (: inner :add (wibox.container.margin dot 0 4 0 0))
  (: inner :add (wibox.container.margin sparkle 0 4 0 0))
  (: inner :add label)

  (local pill (wibox.container.background
                (wibox.container.margin inner 10 10 0 0)))

  (pill:connect_signal "mouse::enter"
    (fn [] (set pill.bg (or ai.surface "#22262B"))))
  (pill:connect_signal "mouse::leave"
    (fn [] (set pill.bg nil)))

  (pill:connect_signal "button::press"
    (fn [_ _ _ btn]
      (when (and (= btn 1) widget-instance)
        (: widget-instance :toggle))))

  (fn pill.set_thinking [_ enabled]
    (set thinking enabled)
    (if enabled
        (do
          (set pulse-on true)
          (when pulse-timer (pulse-timer:stop) (set pulse-timer nil))
          (set pulse-timer
            (gears.timer
              {:timeout   0.7
               :call_now  false
               :autostart true
               :callback  (fn []
                            (set pulse-on (not pulse-on))
                            (dot:emit_signal "widget::redraw_needed"))})))
        (do
          (when pulse-timer (pulse-timer:stop))
          (set pulse-timer nil)))
    (dot:emit_signal "widget::redraw_needed"))

  pill)

M
