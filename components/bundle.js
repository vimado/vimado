/* @ds-bundle: {"format":4,"namespace":"Vimado","components":[]} */
/* vimado — optional behaviour for the CSS kit. Vanilla, no framework, no network.
   Vimado.mount(root) wires every widget under root once; markup works without it (static). */
(function () {
  "use strict";

  function each(root, sel, fn) {
    Array.prototype.forEach.call(root.querySelectorAll(sel), fn);
  }
  function once(el, key) {
    if (el.dataset[key]) return false;
    el.dataset[key] = "1";
    return true;
  }

  /* Tabs: .wm-tabs > .wm-tab[data-tab], panels .wm-tab-panel[data-tab] in the same [data-tabs] scope */
  function tabs(root) {
    each(root, ".wm-tabs", function (strip) {
      if (!once(strip, "wmTabs")) return;
      var scope = strip.closest("[data-tabs]") || strip.parentNode;
      strip.addEventListener("click", function (e) {
        var tab = e.target.closest(".wm-tab");
        if (!tab || tab.classList.contains("is-disabled") || e.target.closest(".x")) return;
        each(strip, ".wm-tab", function (t) {
          t.classList.toggle("is-active", t === tab);
          t.setAttribute("aria-selected", t === tab ? "true" : "false");
        });
        var id = tab.getAttribute("data-tab");
        if (id) each(scope, ".wm-tab-panel[data-tab]", function (p) { p.hidden = p.getAttribute("data-tab") !== id; });
      });
    });
  }

  /* Accordion: .wm-accordion[data-multiple] keeps several open */
  function accordion(root) {
    each(root, ".wm-accordion", function (acc) {
      if (!once(acc, "wmAcc")) return;
      acc.addEventListener("click", function (e) {
        var head = e.target.closest(".wm-accordion-head");
        if (!head) return;
        var item = head.parentNode;
        var open = !item.classList.contains("is-open");
        if (!acc.hasAttribute("data-multiple")) each(acc, ".wm-accordion-item", function (i) { i.classList.remove("is-open"); });
        item.classList.toggle("is-open", open);
        head.setAttribute("aria-expanded", open ? "true" : "false");
      });
    });
  }

  /* SplitPane: drag .wm-split-bar; data-min (percent, default 15) */
  function split(root) {
    each(root, ".wm-split", function (sp) {
      if (!once(sp, "wmSplit")) return;
      var bar = sp.querySelector(":scope > .wm-split-bar");
      var first = sp.querySelector(":scope > .wm-split-pane");
      if (!bar || !first) return;
      var vertical = sp.classList.contains("v");
      var min = parseFloat(sp.getAttribute("data-min") || "15");
      bar.addEventListener("pointerdown", function (e) {
        bar.setPointerCapture(e.pointerId);
        bar.classList.add("is-drag");
        var box = sp.getBoundingClientRect();
        function move(ev) {
          var pct = vertical ? (ev.clientY - box.top) / box.height * 100 : (ev.clientX - box.left) / box.width * 100;
          pct = Math.max(min, Math.min(100 - min, pct));
          first.style.flex = "0 0 " + pct + "%";
        }
        function up() {
          bar.classList.remove("is-drag");
          bar.removeEventListener("pointermove", move);
          bar.removeEventListener("pointerup", up);
        }
        bar.addEventListener("pointermove", move);
        bar.addEventListener("pointerup", up);
      });
    });
  }

  /* Select: click toggles .is-open; option click sets the value */
  function select(root) {
    each(root, ".wm-select:not(.multi)", function (sel) {
      if (!once(sel, "wmSelect")) return;
      sel.addEventListener("click", function (e) {
        var opt = e.target.closest(".wm-select-opt");
        if (opt) {
          each(sel, ".wm-select-opt", function (o) { o.classList.toggle("is-selected", o === opt); });
          var v = sel.querySelector(".wm-select-value");
          if (v) { v.textContent = opt.textContent; v.classList.remove("placeholder"); }
        }
        sel.classList.toggle("is-open", !opt && !sel.classList.contains("is-open"));
      });
    });
    each(root, ".wm-select.multi .x", function (x) {
      if (!once(x, "wmX")) return;
      x.addEventListener("click", function () { var c = x.closest(".wm-chip"); if (c) c.remove(); });
    });
  }

  function mount(root) {
    root = root || document;
    tabs(root); accordion(root); split(root); select(root);
    return root;
  }

  window.Vimado = { mount: mount, version: "3" };
  window.Fllowm = window.Vimado; /* deprecated alias from the fllowm name; remove in a later release */
})();
