# Testing vimado on somewm

vimado is an AwesomeWM 4.3 config; [somewm](https://somewm.org) (Wayland, awesome's Lua API) is its second, best-effort
backend (#216; installing and starting it: [INSTALL.md](../INSTALL.md#somewm)). `vimado/compat.lua` is the seam: on
awesome each call is the 4.3 one.

`make test-somewm` boots vimado on somewm's headless test host (private bus, no host display). It isn't part of
`make check`.

## What it checks

`spec/somewm/run.sh`:

- Maps and closes a GTK3 client (python-gobject), for vimado's manage / unmanage handlers; freezes and thaws it. somewm
  draws no dashed frozen border (clients stay rectangular), so only the frozen border colour and titlebar word show.
- Switches to a de then an fr layout: the digit-row fold and `modal.key`'s level follow. somewm has no keymap API, so
  vimado compiles its RMLVO with `xkbcli`, from libxkbcommon (`libxkbcommon-tools` on Ubuntu); without it a `us` fold
  only.
- Clay draws whole: both skins' top bars and a real client's titlebars (a second boot under nahui-vivid), the power
  dialog's screentone, the nahui titlebar foot's glyphs, the sysmon cells, the sidebar's minimap cells (a press on one
  reaches its client) and player, the palette with its pick list (in both skins), the desk menu, the mark bubble and the
  keyhint panel.
- With vimado AI on the integration tests' mock Ollama: its chat and bar pill.
- Two clients' distinct ids (`compat.client_id`: somewm's `c.id`, kept by its in-place reload) and their lines across
  `awesome.restart()`.
- vimado's toasts and a D-Bus one, in the MCP notification log; the MCP tools ported to somewm's APIs
  ([docs/mcp.md](mcp.md#somewm)).
- Screens, through somewm's outputs and `wlr-randr` (`spec/somewm/screens.sh`).
- The autostart apps, once and not again on a reload (`spec/somewm/autostart.sh`).
- Opens the on-demand chrome and lists the widgets Clay refuses.

`spec/somewm/clients.sh`, after it:

- Maps Wayland clients (kitty, `gtk3-demo` on `GDK_BACKEND=wayland`) and runs MCP's read and act tools against them.
- Types modal keys with `wtype`: normal mode, passthrough of a global to the grabber, nothing leaking to the client.
- vimado's on-screen keyboard types into a client and into the grabber (#467).
- Needs `kitty`, `gtk3-demo` (gtk3-demos), `wtype`, `socat`, `jq`.

## Build somewm for the test

Build somewm v2.1.0 into a throwaway prefix (wlroots comes as a bundled meson wrap):

```sh
git clone --depth 1 -b v2.1.0 https://github.com/trip-zip/somewm ~/.cache/somewm-src
cd ~/.cache/somewm-src
meson setup build --prefix ~/.cache/somewm -Dlua_pkg=lua5.3 -Dpam=disabled -Dsystemd=disabled --buildtype=release
ninja -C build install && rm -rf build
```

Then run `make test-somewm SOMEWM_PREFIX=~/.cache/somewm` in the checkout. An installed somewm works too, LuaJIT builds
included: `SOMEWM_PREFIX=/usr` for the AUR `somewm-git`.

somewm after v2.1.0 (seen on 2.1.2.r69) requires GLES2, also on the headless host: v2.1.0's fallback to pixman is gone.
Without a GPU it renders with llvmpipe and needs read-write access to `/dev/udmabuf` (group `kvm` on Arch); without it
`test start` fails with `couldn't create allocator`.
