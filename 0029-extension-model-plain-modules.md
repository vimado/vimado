---
status: accepted
---

# 29. Extension model: plain modules, functions as knob values

Date: 2026-12-22

## Status

Accepted (plan approved by the maintainer on 2026-12-22, #647). Sets the shape for the pluggable-vimado
epic's children X2-X9 (#648-#657).

## Context

Epic #504 lets people extend vimado's chrome (bar, gutter, notifications, cells, modes, rules) from
their own Lua. Three questions had to be settled before any slot ships: the extension model, the
public surface and its versioning, and what happens when user code raises.

What the code does today:

- `settings.load_user` `loadfile`s `config.lua`, which must return a table. `settings.check_user`
  re-runs that chunk inside the live session on every save (`vimado/reloader.lua`, #290) to decide
  between restarting and toasting a refusal. So whatever a config does while loading runs again
  in the live awesome each time it is saved.
- `settings.merge` copies functions through untouched; maps merge, lists replace whole. A list
  knob such as `wibar.right = { ... }` therefore replaces the default list, with no splice rules.
- Functions as knob values exist already: `settings.check_action` accepts `run = function`, and
  `vimado/userkeys.lua` calls `run(ctx)` with one context table (client, screen, key, count, ...)
  under `xpcall`, logging the traceback and toasting the error. `bindings.user_merge` merges
  user keys strictly: a clash is skipped and reported, never overridden (0016).
- A config that fails validation is skipped whole, with a warning (`user_layer`).
- There are 24 `vimado::*` signals across 35 emit sites, all undocumented. `vimado::config_changed`
  fires only from MCP's `vimado_config_apply`, never on reload (a reload is `awesome.restart()`).
  `vimado::modal`'s info carries `table`, the live keytable. `vimado::lines` (s, at, delta) misses a
  reorder, which `vimado::line_moved` (s, from, to) reports.
- Existing containment: `vimado/notifications.lua` falls back to awful's box when vimado's template
  raises; `vimado/modes.lua` `protected()` xpcalls modal effects.
- There is no version marker; CHANGELOG has `Unreleased` with `Added` / `Breaking`. Knob renames
  go through `settings.ALIASES` / `DEPRECATED` with a startup toast.

Options for the model:

| Option | For | Against |
|---|---|---|
| A. Plain Lua modules; slots and functions as knob values (`wibar.right = { "clock", require("mine.mpd").cell }`) | One config shape. `settings` checks a function's type without calling it. merge already carries functions. Same pattern as `keys.run`. | Startup code with side effects (signal subscriptions) needs a home. |
| B. A `vimado.extend{ name, bar = ..., on = ... }` registry | One name per extension (clear toasts), a lifecycle. | Registers while the config loads, so `check_user` re-registers into the live session on every save. Two ways to do everything. A plugin framework, which the epic rules out (KISS). |

## Decision

**Model: option A.**

- A config is plain Lua: `config.lua` plus modules under the config dir (X2). It returns data;
  where a knob takes behaviour, the value is a function.
- **Loading a config has no side effects.** A module may define functions and tables at load
  time, never subscribe, spawn or build widgets, since `check_user` evaluates it again in the
  live session. Startup code goes in a new list knob `init = { fn, ... }`: each `fn(ctx)` runs
  once per start, after `setup` finishes and on every restart too (unlike `autostart`'s
  first-start marker).
- **One calling convention.** Every user function takes a single `ctx` table, as `userkeys.run`
  does. A ctx gains fields over time; none is removed or repurposed without a major bump.
  Helpers come from `require("vimado.api")`, never as extra arguments. This replaces the drafts'
  `function(s, api)` and `function(c)`.
- **`vimado.*` is vimado's namespace.** X2 refuses a `vimado/` directory under the config dir. Only
  `vimado.api` is promised: requiring another `vimado.*` module works but is unsupported and may
  break in any release.

**Public surface.**

- Public = the `vimado.api` entries (X3), each function knob's ctx fields, and these signals,
  subscribed through `api.on(name, fn)`, which returns an undo. Only the payload listed here is
  promised:
  - `vimado::modal` (event, info): `mode`, `mode_label`, `label`, `pending`, `count`, `keys`,
    `once`, `recording`. `info.table` is internal.
  - `vimado::lines` (s, at, delta) and `vimado::line_moved` (s, from, to).
  - `vimado::zen` (s, on).
  - `vimado::battery` (b): `level`, `status`.
  - `vimado::registers` ().
- `vimado::config_changed` stays internal: it means "an MCP agent applied live keys", not "the
  config changed". Every other `vimado::*` and `manga::*` signal stays internal.
- `vimado.api.version` is a semver string, `1.0.0` when X3 lands. Each CHANGELOG release gets an
  `### API` subsection: an addition (entry, ctx field, signal, payload field) is a minor bump; a
  change or removal is a major bump and is repeated under `Breaking`. A removed name keeps a
  deprecated alias with a startup toast for one release, as knob renames do.

**Failure containment.**

- Every user function runs through one wrapper, `vimado/guard.lua`, extracted from
  `userkeys.run`'s xpcall by whichever of X2 or X9 lands first. It writes the traceback to stderr
  and the MCP log ring and names the site by knob path plus `debug.getinfo(fn).short_src:line`,
  so the user's module shows.
- Toasts: an action the user pressed (`keys`, `mode_keys`, user mode keys) toasts on every error,
  as today. A function vimado calls (cell build, poll, parse, signal handler, rule callback, label,
  template, `init`) toasts once per site per session and keeps logging.
- Fallback per site: a cell or section builder that raises leaves its slot empty; a label or
  template falls back to vimado's own; a poll keeps its last value; a rule callback is skipped and
  the rest of the manage chain runs.
- Type and shape errors stay load-time: `settings` refuses the file as today (fail fast).
- Not contained: an endless loop or a blocking call freezes awesome. There is no sandbox or
  timeout; long work goes through `api.spawn`. The docs say so.

## Consequences

- No plugin framework: an extension is a module whose functions are named in the config. Order
  and placement live in the knobs (bar lists, gutter sections), so they are visible in one file.
- `check_user` and `reload_on_save` keep working unchanged, at the cost of the "no side effects
  at load" rule, which users must learn; the docs and X11's examples show `init` for it.
- The ctx convention makes adding context cheap and keeps user functions compatible across minor
  releases; the price is one table per call, negligible next to a widget draw.
- Signals outside the list can change or go in any PR. Making one public later is a minor API
  bump with its payload documented in docs/API.md.
- A broken user module costs one slot, not the bar or the session, and its author learns which
  module once; repeat errors are in the log, not on screen.
- Functions in the config can't cross JSON: MCP tools and watcher / widget state must carry
  names, not functions (X4, X7). `vimado_restart`'s overlay stays data only.
- Children: X2 (#648) gets the `vimado/` refusal, the load rule and possibly the guard; X3 (#649)
  the signal list, `api.version` and `init`; X4-X7 (#650, #652, #654, #655) the ctx signature and
  their fallbacks; X9 (#657) keeps a separate unvalidated `rules` knob whose callbacks are guarded.

## Amendment: the `vimado::battery` payload (2026-12-22, #649)

The Decision promised `vimado::battery` as (b): `level`, `status`. The signal never carried `status`:
`vimado/widgets/battery.lua` emits `{ pct, charging, level }` (`level` is `"ok"`, `"low"` or
`"critical"`), and the cells already read those. The promised payload is `level`, `pct`, `charging`,
as docs/API.md (vimado.api 1.0.0) lists it.

- Fix the promise, not the signal: `charging` is the boolean a handler needs (the sysfs status
  string would leak a kernel detail into the API), and renaming the emitted fields would break the
  bar's cells for no gain (YAGNI).
- No API bump: nothing could rely on `status`, since it was never emitted.
