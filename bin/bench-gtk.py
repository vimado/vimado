#!/usr/bin/env python3
"""bin/bench-gtk.py: a GTK3 window for bin/bench-wm-ops.sh -X (#787).

A stand-in for a GTK app on the desk: widgets that paint the theme's accent
(a suggested-action button, a selected row, a checked box, a progress bar,
a scale, a focused entry), so a slot flip through xsettingsd re-themes and
repaints it as a real app would. Told apart by its WM_CLASS instance.

Usage: bench-gtk.py INSTANCE TITLE
"""

import sys

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gtk  # noqa: E402


def main() -> None:
    inst, title = sys.argv[1], sys.argv[2]
    win = Gtk.Window(title=title)
    win.set_wmclass(inst, "BenchGui")
    win.set_default_size(640, 480)
    win.connect("destroy", Gtk.main_quit)

    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, margin=8)
    bar = Gtk.Box(spacing=6)
    ok = Gtk.Button(label="Open")
    ok.get_style_context().add_class("suggested-action")
    bar.pack_start(ok, False, False, 0)
    bar.pack_start(Gtk.Button(label="Cancel"), False, False, 0)
    check = Gtk.CheckButton(label="Follow the ink")
    check.set_active(True)
    bar.pack_start(check, False, False, 0)
    sw = Gtk.Switch()
    sw.set_active(True)
    bar.pack_start(sw, False, False, 0)
    box.pack_start(bar, False, False, 0)

    entry = Gtk.Entry(text="~/dev/vimado/vimado/ink.lua")
    box.pack_start(entry, False, False, 0)
    progress = Gtk.ProgressBar(fraction=0.6)
    box.pack_start(progress, False, False, 0)
    box.pack_start(
        Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 1), False, False, 0
    )

    store = Gtk.ListStore(str, str)
    for i in range(200):
        store.append([f"row {i:03d}", f"vimado/module_{i % 37}.lua"])
    view = Gtk.TreeView(model=store)
    for col, name in enumerate(("Name", "Path")):
        view.append_column(Gtk.TreeViewColumn(name, Gtk.CellRendererText(), text=col))
    view.get_selection().select_path(Gtk.TreePath.new_from_string("3"))
    scroll = Gtk.ScrolledWindow()
    scroll.add(view)
    box.pack_start(scroll, True, True, 0)

    win.add(box)
    win.show_all()
    entry.grab_focus()
    Gtk.main()


if __name__ == "__main__":
    main()
