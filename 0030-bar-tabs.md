---
status: accepted
---

# 30. Bar tabs: the focused task as an inlaid titlebar

Date: 2026-12-22

## Status

Accepted (merged in #703; #701, folds in #697). The maintainer picked variant B on 2026-12-22 from the three drawn
in the vimado artifact's BarTabs card, with the open questions answered as below.

## Context

Every tiled client spends a titlebar's height (manga 26 px, nahui 22 px) on a title, property
glyphs and, in manga, `– □ ×`. The top bar already knows the clients, so the same facts are drawn
twice. The two skins also handle windows differently today:

| | manga | nahui |
|---|---|---|
| Bar middle | tasklist (`vimado/tasklist.lua`): the focused task shows its class, others their name cut to `tasklist.max_chars`; shrink, then `+n`; hidden under `wibar.tasklist_min` (2) clients | the focused client's `app · title` centred (`nahui_title`); no other client is on the bar |
| Bar controls | `ctls` cell (#517): the focused client's `□ ×` after the tasklist, detached from its task | the same cell after the title, line pictograms |
| Titlebar | 26 px ink, uppercase title, props left, `– □ ×` right | 22 px surface-0, focus dot, props, title, mark bubble, `Mod+N`; no buttons |
| Property glyphs | titlebar (all `ctl_fg`); on a task only when its client has no titlebar | titlebar (accent / agent inks); no tasks to carry them |
| Mark letter | on the task | on the titlebar |
| Minimize | titlebar `–`, or a click on the focused task | keys only |
| Floating / dialog | always a titlebar (`titlebars_on_tiled` covers tiled clients only) | same |

A titlebar-less client already has a partial tab: its task carries its glyphs and a close
(`tasklist.task_close`), but the focused one hands the close to the detached `ctls` cell.

## Decision

Variant B, focus tab + chips. Considered (one behaviour in both skins, each skin's own look):

- **A. Equal tabs.** Every client on the viewed lines is a tab of equal width; one client fills
  the middle. The focused tab carries app glyph, property glyphs, `app · title`, `– □ ×`.
- **B. Focus tab + chips (taken).** The focused tab is the titlebar moved into the bar: it
  takes all the room the others leave, at least 40 % of the middle. Other tabs are chips at their
  natural width (glyph, name cut to `max_chars`, `×` on hover; always shown at touch / tv).
  Chips shrink to 56 px, then fold into `+n`; the focused tab never folds.
- **C. Layout-aware strips.** B's bar; tiled clients keep the slim zen strip while the layout
  shows several clients, and lose it in `max`, `scroll` and one-client lines.

What ships, from B and the maintainer's answers:

- Tabs follow the line's client order, the gutter minimap's, so tab *i* is minimap cell *i* and a
  focus change grows a tab in place.
- The `ctls` cell folds into the focused tab and gains minimize. manga: mono glyphs, close in
  `ctl_close_fg`, focus = `task_bg_focus` + 2 px accent underline. nahui: 24-grid pictograms in
  `fg_2`, focus = `surface_2` + 2 px accent top bracket (the focused tag's mark).
- Floating and dialog clients keep their titlebar (their drag handle); their tab is a chip with
  the floating glyph and widens when focused like any other.
- Each screen's bar shows its own last-focused client as the wide tab, dimmed and without
  controls when focus is on another screen.
- Zen hides the bar, so tiled clients get the zen strip back; hover or a mode reveals the tabs.
- A click on a chip focuses it (a minimized one comes back); a click on the focused tab does
  nothing; long press or middle-click opens the client actions; controls `hit_min` wide.
- The chips stay with the gutter on, though the minimap lists the same clients: the bar is where
  the eye already is, the gutter can be hidden (`Zb`).
- Each tab is one vimado/draw canvas with hit rects (#697), so somewm draws it as an imagebox and
  the plan keeps running on the solved box (#414).
- Knobs: tabs follow `titlebars_on_tiled`; its default becomes `false` (tabs out of the box).
  `true` restores the titlebars, today's tasklist and the `ctls` cell. `wibar.tasklist_min` applies
  to the old look only.

Why B over A and C: it is the only variant where one client and many clients read the same way (the focused
tab is always "the titlebar", the rest a list of names); it keeps nahui's centred title as its
focus tab, so nahui gains a tasklist without losing its identity; and it reuses the
`tasklist.plan` water-fill with one change (the focused task's floor is the room left).

## Consequences

- Tiled clients gain 22-26 px of height each; the window's title, glyphs and controls move to
  one place per screen.
- A window no longer names itself where it sits: the focus border and the tab order (= minimap
  order) carry the mapping. C would have kept names in place at the cost of the strips.
- nahui's bar grows a tasklist: its `tasks` cell changes from `nahui_title` to the tab row.
- The `ctls` cell id stays valid in `wibar.center` and draws nothing in tab mode, so user
  configs that list it keep loading.
- One canvas per tab replaces a ~15-node template: fewer widgets per focus change (#697),
  hit testing moves into a pure module.
