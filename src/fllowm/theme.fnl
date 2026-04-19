;; src/fllowm/theme.fnl
(local M {})

(fn dark []
  (let [surface-1 "#141619"
        surface-2 "#22262B"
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
    (set t.bg_minimize bg)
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
    t))

(fn light []
  (let [surface-1   "#FFFFFF"
        surface-2   "#F7F4EE"
        wibar-bg    "#F3F0EA"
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
    (set t.bg_minimize surface-2)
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
    t))

(set M.dark  (dark))
(set M.light (light))

M
