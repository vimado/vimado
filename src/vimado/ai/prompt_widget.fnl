;; src/vimado/ai/prompt_widget.fnl
(local wibox (require :wibox))
(local awful (require :awful))
(local gears (require :gears))
(local naughty (require :naughty))

(fn get-naughty []
  (or _G.naughty (require :naughty)))

;; the ai ink from theme.lua's theme.ai, as the bar pill reads it; nil before
;; beautiful.init (fllowm's cfg.theme_ai: vimado's config.merge never kept it)
(fn theme-ai []
  (. (require :beautiful) :ai))

(local M {})

(fn M.create [cfg]
  (local instance {})
  (set instance._cfg cfg)
  (set instance.textbox        (wibox.widget.textbox))
  (set instance._visible       true)
  (set instance._loading       false)
  (set instance._confirming    false)
  (set instance._prompting     false)
  (set instance._confirm_notif nil)
  (set instance._on_input_cb   (fn [_input] nil))
  (set instance._on_clear_cb   (fn [] nil))

  (fn instance.add_message [self role text]
    (let [urgency   (if (= role :error) :critical :normal)
          title     (if (= role :code)      "vimado AI [lua]"
                        (= role :assistant) "vimado AI suggestion"
                                            "vimado AI")
          ai-fg     (?. (theme-ai) :fg)
          use-ai    (and (= role :assistant) ai-fg)]
      (if use-ai
          ((. (get-naughty) :notify)
            {:title title :text (tostring text) :urgency urgency
             :border_color ai-fg})
          ((. (get-naughty) :notify)
            {:title title :text (tostring text) :urgency urgency}))))

  (fn instance.set_loading [self is-loading]
    (set self._loading is-loading)
    (when is-loading
      ((. (get-naughty) :notify) {:title "vimado AI" :text "thinking…"})))

  (fn instance.clear [_self] nil)
  (fn instance.hide [_self] nil)

  (fn instance.show [self]
    (when (not (or self._confirming self._prompting))
      (: self :_start_prompt)))

  (fn instance.toggle [self]
    (: self :show))

  (fn instance.prompt_confirm [self question on-yes on-no]
    (when self._confirm_notif
      ((. (get-naughty) :destroy) self._confirm_notif)
      (set self._confirm_notif nil))
    (set self._confirm_notif
         ((. (get-naughty) :notify) {:title "vimado AI" :text question :timeout 0}))
    (set self._confirming true)
    (var submitted false)
    (awful.prompt.run
      {:prompt       "[y/n] "
       :textbox      self.textbox
       :history_path nil
       :exe_callback  (fn [input]
                        (set submitted true)
                        (let [notif self._confirm_notif]
                          (set self._confirming    false)
                          (set self._confirm_notif nil)
                          (when notif ((. (get-naughty) :destroy) notif))
                          (if (or (= (: input :lower) "y")
                                  (= (: input :lower) "yes"))
                              (when on-yes (on-yes))
                              (when on-no  (on-no)))
                          (: self :_start_prompt)))
       :done_callback (fn []
                        (when (not submitted)
                          (let [notif self._confirm_notif]
                            (set self._confirming    false)
                            (set self._confirm_notif nil)
                            (when notif ((. (get-naughty) :destroy) notif))
                            (when on-no (on-no))
                            (: self :_start_prompt))))}))

  (fn instance._start_prompt [self]
    (set self._prompting true)
    (var submitted false)
    (awful.prompt.run
      {:prompt       (or (and self._cfg self._cfg.widget self._cfg.widget.prompt)
                         (if (theme-ai)
                             (string.format "<span foreground='%s'>\u{2726}</span> "
                               (or (. (theme-ai) :fg) "#B488E8"))
                             "> "))
       :textbox      self.textbox
       :history_path (.. (gears.filesystem.get_xdg_data_home) "/vimado/ai-prompt-history")
       :exe_callback  (fn [input]
                        (set submitted true)
                        (set self._prompting false)
                        (if (or (= input nil) (: input :match "^%s*$"))
                            (: self :_start_prompt)
                            (= (: input :lower) "/clear")
                            (do
                              (self._on_clear_cb)
                              (: self :_start_prompt))
                            (do
                              (self._on_input_cb input)
                              (: self :_start_prompt))))
       :done_callback (fn []
                        (when (not submitted)
                          (set self._prompting false)
                          (: self.textbox :set_text "")))}))

  instance)

M
