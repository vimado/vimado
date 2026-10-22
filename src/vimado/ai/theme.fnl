;; src/vimado/ai/theme.fnl
(local M {})

(fn dark []
  (let [surface-0 "#141619"
        surface-1 "#1A1D21"
        surface-2 "#22262B"
        surface-3 "#2B3036"
        surface-4 "#363C44"
        bg        "#0E1012"
        fg-1      "#F2EEE6"
        fg-2      "#B4B0A8"
        fg-3      "#7A7870"
        fg-4      "#4B4A46"
        accent    "#F5A524"
        accent-fg "#0E1012"
        danger    "#E26D6D"
        violet    "#B488E8"
        border-subtle  "#1C1F23"
        border-default "#22262B"
        t {}]
    (set t.bg_normal   surface-1)
    (set t.bg_focus    accent)
    (set t.bg_urgent   danger)
    (set t.bg_minimize surface-0)
    (set t.bg_systray  surface-1)
    (set t.fg_normal   fg-2)
    (set t.fg_focus    fg-1)
    (set t.fg_urgent   fg-1)
    (set t.fg_minimize fg-4)
    (set t.wibar_height 24)
    (set t.wibar_bg    surface-1)
    (set t.wibar_fg    fg-1)
    (set t.wibar_border_color border-subtle)
    (set t.wibar_border_width 0)
    (set t.border_width  2)
    (set t.border_normal border-default)
    (set t.border_focus  accent)
    (set t.border_urgent danger)
    (set t.border_marked violet)
    (set t.useless_gap 8)
    (set t.taglist_bg_focus    accent)
    (set t.taglist_fg_focus    accent-fg)
    (set t.taglist_bg_occupied surface-1)
    (set t.taglist_fg_occupied fg-2)
    (set t.taglist_bg_empty    surface-1)
    (set t.taglist_fg_empty    fg-4)
    (set t.taglist_bg_urgent   surface-1)
    (set t.taglist_fg_urgent   danger)
    (set t.tasklist_bg_normal   surface-1)
    (set t.tasklist_fg_normal   fg-2)
    (set t.tasklist_bg_focus    surface-2)
    (set t.tasklist_fg_focus    fg-1)
    (set t.tasklist_bg_minimize surface-1)
    (set t.tasklist_fg_minimize fg-4)
    (set t.tasklist_bg_urgent   surface-1)
    (set t.tasklist_fg_urgent   danger)
    (set t.titlebar_height   20)
    (set t.titlebar_bg_normal surface-1)
    (set t.titlebar_fg_normal fg-3)
    (set t.titlebar_bg_focus  surface-2)
    (set t.titlebar_fg_focus  fg-1)
    (set t.menu_height     24)
    (set t.menu_width      200)
    (set t.menu_bg_normal  surface-1)
    (set t.menu_bg_focus   surface-2)
    (set t.menu_fg_normal  fg-2)
    (set t.menu_fg_focus   fg-1)
    (set t.menu_border_color border-default)
    (set t.menu_border_width 1)
    (set t.notification_bg            surface-1)
    (set t.notification_fg            fg-1)
    (set t.notification_border_color  accent)
    (set t.notification_border_width  2)
    (set t.notification_font          "JetBrains Mono 10")
    (set t.notification_margin        10)
    (set t.notification_width         300)
    (set t.notification_max_height    200)
    (set t.notification_position      "top_right")
    (set t.font "Inter Tight 10")
    (set t.hotkeys_bg               surface-1)
    (set t.hotkeys_fg               fg-1)
    (set t.hotkeys_border_width     1)
    (set t.hotkeys_border_color     border-default)
    (set t.hotkeys_group_margin     24)
    (set t.hotkeys_font             "Inter Tight 11")
    (set t.hotkeys_description_font "JetBrains Mono 9")
    (set t.wallpaper nil)
    (set t.surface_0 surface-0)
    (set t.surface_1 surface-1)
    (set t.surface_2 surface-2)
    (set t.surface_3 surface-3)
    (set t.surface_4 surface-4)
    (set t.ai
      {:fg            "#B488E8"
       :hover         "#C9A4F5"
       :press         "#9A6ED4"
       :soft          "rgba(180,136,232,0.12)"
       :surface       "rgba(180,136,232,0.06)"
       :border        "rgba(180,136,232,0.22)"
       :border_glow   "rgba(180,136,232,0.45)"
       :on_ai         "#0E1012"
       :ready         "#5CC2B3"
       :ready_soft    "rgba(92,194,179,0.14)"
       :thinking      "#B488E8"
       :thinking_soft "rgba(180,136,232,0.14)"
       :stream_dur    1.6
       :tag_colors    ["#F5A524" "#5CC2B3" "#B488E8" "#D98BA8" "#B8CC6E" "#6BA7C8"]})
    t))

(fn light []
  (let [surface-0   "#F3F0EA"
        surface-1   "#FFFFFF"
        surface-2   "#F7F4EE"
        surface-3   "#EFEBE2"
        surface-4   "#FFFFFF"
        wibar-bg    surface-0
        fg-1        "#1A1815"
        fg-2        "#54524C"
        fg-3        "#84827B"
        fg-4        "#B5B3AC"
        accent      "#B87516"
        accent-fg   "#FFFFFF"
        danger      "#B84B4B"
        violet      "#7A52B8"
        border-subtle  "#E8E4DC"
        border-default "#DDD8CE"
        t {}]
    (set t.bg_normal   surface-1)
    (set t.bg_focus    accent)
    (set t.bg_urgent   danger)
    (set t.bg_minimize surface-0)
    (set t.bg_systray  surface-1)
    (set t.fg_normal   fg-2)
    (set t.fg_focus    fg-1)
    (set t.fg_urgent   fg-1)
    (set t.fg_minimize fg-4)
    (set t.wibar_height 24)
    (set t.wibar_bg    wibar-bg)
    (set t.wibar_fg    fg-1)
    (set t.wibar_border_color border-subtle)
    (set t.wibar_border_width 0)
    (set t.border_width  2)
    (set t.border_normal border-default)
    (set t.border_focus  accent)
    (set t.border_urgent danger)
    (set t.border_marked violet)
    (set t.useless_gap 8)
    (set t.taglist_bg_focus    accent)
    (set t.taglist_fg_focus    accent-fg)
    (set t.taglist_bg_occupied surface-1)
    (set t.taglist_fg_occupied fg-2)
    (set t.taglist_bg_empty    surface-1)
    (set t.taglist_fg_empty    fg-4)
    (set t.taglist_bg_urgent   surface-1)
    (set t.taglist_fg_urgent   danger)
    (set t.tasklist_bg_normal   surface-1)
    (set t.tasklist_fg_normal   fg-2)
    (set t.tasklist_bg_focus    surface-2)
    (set t.tasklist_fg_focus    fg-1)
    (set t.tasklist_bg_minimize surface-1)
    (set t.tasklist_fg_minimize fg-4)
    (set t.tasklist_bg_urgent   surface-1)
    (set t.tasklist_fg_urgent   danger)
    (set t.titlebar_height   20)
    (set t.titlebar_bg_normal surface-1)
    (set t.titlebar_fg_normal fg-3)
    (set t.titlebar_bg_focus  surface-2)
    (set t.titlebar_fg_focus  fg-1)
    (set t.menu_height     24)
    (set t.menu_width      200)
    (set t.menu_bg_normal  surface-1)
    (set t.menu_bg_focus   surface-2)
    (set t.menu_fg_normal  fg-2)
    (set t.menu_fg_focus   fg-1)
    (set t.menu_border_color border-default)
    (set t.menu_border_width 1)
    (set t.notification_bg            surface-1)
    (set t.notification_fg            fg-1)
    (set t.notification_border_color  accent)
    (set t.notification_border_width  2)
    (set t.notification_font          "JetBrains Mono 10")
    (set t.notification_margin        10)
    (set t.notification_width         300)
    (set t.notification_max_height    200)
    (set t.notification_position      "top_right")
    (set t.font "Inter Tight 10")
    (set t.hotkeys_bg               surface-1)
    (set t.hotkeys_fg               fg-1)
    (set t.hotkeys_border_width     1)
    (set t.hotkeys_border_color     border-default)
    (set t.hotkeys_group_margin     24)
    (set t.hotkeys_font             "Inter Tight 11")
    (set t.hotkeys_description_font "JetBrains Mono 9")
    (set t.wallpaper nil)
    (set t.surface_0 surface-0)
    (set t.surface_1 surface-1)
    (set t.surface_2 surface-2)
    (set t.surface_3 surface-3)
    (set t.surface_4 surface-4)
    (set t.ai
      {:fg            "#7A52B8"
       :hover         "#9570D0"
       :press         "#6040A0"
       :soft          "rgba(122,82,184,0.10)"
       :surface       "rgba(122,82,184,0.05)"
       :border        "rgba(122,82,184,0.18)"
       :border_glow   "rgba(122,82,184,0.35)"
       :on_ai         "#FFFFFF"
       :ready         "#2E8C7E"
       :ready_soft    "rgba(46,140,126,0.12)"
       :thinking      "#7A52B8"
       :thinking_soft "rgba(122,82,184,0.12)"
       :stream_dur    1.6
       :tag_colors    ["#B87516" "#2E8C7E" "#7A52B8" "#B05070" "#7A9830" "#4878A0"]})
    t))

(set M.dark  (dark))
(set M.light (light))

M
