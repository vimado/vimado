# Session

The power / session dialog over the desk (the manga shell's power menu): a `Dialog` on a desktop scrim.

**Provide** a `wm-scrim` as the last child of `wm-stage` (or of `wm-desktop`, to cover the bars too), holding one `wm-dialog`.

- Scrim: nahui 45% black; manga screentone over 40% ink, and the dialog tilts −1°.
- Name what will be lost, in numbers (active runs, unsaved buffers), before offering the action. Order: cancel · lock · suspend · log out · reboot · shut down; only the last is `danger`.
