{
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const { repo, lines, pages, knobs, themes, home } = window.VIMADO_DOCS, byId = Object.fromEntries(pages.map(p => [p.id, p]));
const of = l => pages.filter(p => p.line === l && !p.adr), ADRS = pages.filter(p => p.adr), first = l => of(l)[0].id;
const store = { get(k) { try { return localStorage.getItem('vimado-' + k); } catch { return null; } }, set(k, v) { try { localStorage.setItem('vimado-' + k, v); } catch {} } };
const HOME = document.title;
const root = document.documentElement, body = document.body, main = $('#main');
const nahui = () => root.dataset.theme.startsWith('nahui');
// ビ, vimado's launcher mark: brush strokes in manga, a hairline in nahui (the design system's FullGutter card)
const mark = () => nahui()
  ? '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4.15 6.3V19.42H17.7M4.15 12.88H12.6M13.9 3.1L15.3 7.8M18.8 3.1L20.2 7.8"/></svg>'
  : '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3.27" aria-hidden="true"><path d="M3.82 5.45V19.09H18.55M3.82 12.55H13.09"/><path stroke="none" fill="currentColor" d="M12.4 2.18H14.9L16.6 8.73H14.1ZM17.3 2.18H19.8L21.5 8.73H19Z"/></svg>';

/* themes: every id of tokens.json, by skin */
const THEMES = ['manga', 'nahui'].map(s => [s, themes.filter(t => t.id.startsWith(s)).map(t => [t.id.slice(s.length + 1), t.sign])]);
const SKIN = { manga: 'manga, ink on newsprint', nahui: 'nahui, dense and calm' };
$('#themes').innerHTML = THEMES.map(([s, l]) => `<h2>${SKIN[s]}</h2>` + l.map(([n, k]) => `<button type="button" role="radio" data-set-theme="${s}-${n}"><span class="sw3" data-theme="${s}-${n}"><i style="background:var(--bg)"></i><i style="background:var(--fg-1)"></i><i style="background:var(--accent)"></i></span>${s}-${n}${k ? ' ' + k : ''}</button>`).join('')).join('');
const setTheme = (id, keep = true) => {
  root.dataset.theme = id; $('.themebtn span').textContent = id.replace(/^\w+-/, ''); $('.themebtn').setAttribute('aria-label', 'Theme: ' + id);
  $$('#themes button').forEach(b => b.setAttribute('aria-checked', b.dataset.setTheme === id));
  $('.home').innerHTML = `${mark()}<span class="brand">vimado</span>`; draw(); captures();
  if (keep) store.set('theme', id);
};
// a capture the docs have in both skins follows the page's skin
const captures = () => $$('img[data-midnight]').forEach(i => {
  const light = getComputedStyle(root).colorScheme === 'light', to = !nahui() ? '' : light && i.dataset.paper ? 'paper' : 'midnight', cap = i.closest('figure')?.querySelector('figcaption');
  i.dataset.manga ||= i.getAttribute('src'); i.dataset.alt ||= i.alt;
  const alt = to ? i.dataset.alt.replace('manga-kami', 'nahui-' + to) : i.dataset.alt; if (cap?.textContent === i.alt) cap.textContent = alt;
  i.alt = alt; const src = to ? i.dataset[to] : i.dataset.manga; if (i.getAttribute('src') !== src) i.src = src;
});
const themePop = on => { $('#themes').hidden = !on; $('.themebtn').setAttribute('aria-expanded', on); if (on) $('#themes [aria-checked="true"]').focus(); };
$('.themebtn').onclick = () => themePop($('#themes').hidden);
$('#themes').onkeydown = e => { const b = $$('#themes button'), i = b.indexOf(document.activeElement), d = { ArrowDown: 1, ArrowUp: -1 }[e.key]; if (d) { e.preventDefault(); b[(i + d + b.length) % b.length].focus(); } };

/* chrome */
const piece = (p, tag = 'span', extra = '') => `<${tag} class="piece${p.kind === 'ref' ? ' ref' : ''}${first(p.line) === p.id ? ' master' : ''}" ${extra}>${p.label}</${tag}>`;
const names = (l, cur) => { const row = p => `<li><a href="#${p.id}"${p.id === cur ? ' aria-current="page"' : ''}>${piece(p).replace('class="piece', `aria-hidden="true" class="piece${p.id === cur ? ' on' : ''}`)}<span>${esc(p.title)}</span>${p.id === 'dev-adr' ? `<b class="fold">${ADRS.length}</b>` : ''}</a></li>${p.id === 'dev-adr' && byId[cur]?.adr ? row(byId[cur]).replace('<li>', '<li class="in">') : ''}`, r = of(l).filter(p => p.kind === 'ref'); return `<ul class="names">${of(l).filter(p => p.kind !== 'ref').map(row).join('')}${r.length ? '<li class="sep">reference</li>' + r.map(row).join('') : ''}</ul>`; };
const chrome = p => {
  const cur = p?.line;
  $('.gutter').innerHTML = lines.map((l, i) => l.id === cur
    ? `<div class="line view"><a href="#${first(l.id)}"><b>${i + 1}</b>${l.name}</a>${names(l.id, p.id)}</div>`
    : `<div class="line"><a href="#${first(l.id)}"><b>${i + 1}</b>${l.name}</a><div class="cells">${of(l.id).map(q => piece(q, 'a', `href="#${q.id}" title="${esc(q.title)}" aria-label="${esc(q.title)}"`)).join('')}</div></div>`).join('');
  $('.lines-in-bar').innerHTML = lines.map((l, i) => `<a href="#${first(l.id)}"${l.id === cur ? ' aria-current="true"' : ''}><b>${i + 1}</b>${l.name}</a>`).join('');
  $('nav.row').innerHTML = lines.map((l, i) => `<button type="button" data-line="${l.id}" aria-expanded="false" aria-controls="sheet" class="${l.id === cur ? 'view' : ''}"><b>${i + 1}</b>${l.name}</button>`).join('');
};
const sheet = l => { const s = $('#sheet'), open = l && s.dataset.line !== l; s.hidden = !open; s.dataset.line = open ? l : ''; $$('nav.row [data-line]').forEach(b => b.setAttribute('aria-expanded', open && b.dataset.line === l)); if (open) { const n = lines.findIndex(x => x.id === l); s.innerHTML = `<h2>${n + 1} ${lines[n].name}</h2>${names(l, page?.id)}`; } };
$('nav.row').onclick = e => { const b = e.target.closest('[data-line]'); if (b) sheet(b.dataset.line); };
const gutter = on => { body.classList.toggle('nogut', !on); $('.gtoggle').setAttribute('aria-pressed', on); store.set('gutter', on ? '1' : '0'); };
$('.gtoggle').onclick = () => gutter(body.classList.contains('nogut'));

/* pages */
let page = null, spy;
const doc = p => {
  const n = pages.indexOf(p), prev = pages[n - 1], next = pages[n + 1], ref = p.kind === 'ref', line = lines.findIndex(l => l.id === p.line) + 1;
  const xref = !ref && (p.keys.length || p.ref.length) ? `<p class="xref"><b>In the reference:</b> ${p.keys.map(k => `<a href="#customize-knobs/${k}"><code>${k}</code></a>`).join(' ')}${p.ref.map(([i, t]) => `<a href="#${i}">${esc(t)}</a>`).join(' ')}</p>` : '';
  main.className = 'stage';
  main.innerHTML = `<article class="client focus${ref ? ' is-ref' : ''}"><div class="tb"><span>${p.adr ? `<span>${p.adr.status}</span>` : ref ? '<span title="Generated: pinned to the code">▪ generated</span>' : first(p.line) === p.id ? '<span title="First page of its line">★</span>' : ''}</span><span class="ttl">${line} ${esc(lines[line - 1].name)}: ${p.adr ? 'ADR ' + p.adr.n : esc(p.title)}</span><span class="ctl">${p.adr?.sup ? `<a class="readnew" href="#dev-adr-${p.adr.sup}">Read ${p.adr.sup} instead</a>` : ''}<button type="button" class="max" aria-label="Widen the page" title="Widen the page">⤢</button></span></div>
  <div class="page">${p.adr ? `<p class="crumb"><a href="#dev-adr">Decisions</a> / ${p.adr.n}</p>` : ''}<h1>${esc(p.title)}</h1>${p.lead ? `<p class="lead">${p.lead}</p>` : ''}${ref ? `<div class="gen"><b>▪</b><span>${p.gen} Guides explain why and how.</span></div>` : xref}${p.adr ? '' : '<details class="minitoc"><summary>On this page</summary><nav></nav></details>'}${p.html}
  <nav class="turn" aria-label="Next and previous page">${prev ? `<a href="#${prev.id}"><span class="kbd">b</span><span>${prev.adr ? prev.adr.n + ' ' : ''}${esc(prev.title)}</span></a>` : '<i></i>'}${next ? `<a href="#${next.id}"><span>${next.adr ? next.adr.n + ' ' : ''}${esc(next.title)}</span><span class="kbd">w</span></a>` : ''}</nav></div></article>
  <aside class="client toc"><div class="tb"><span title="Docked beside the page">⊏</span><span class="ttl">on this page</span><span></span></div><nav aria-label="On this page"></nav></aside>`;
  const hs = $$('.page h2[id], .page h3[id]').filter(h => !ref || h.tagName === 'H2' || !h.closest('.ent')?.querySelector('h2'));
  const toc = hs.map(h => `<a class="${h.tagName === 'H3' ? 'l3' : ''}" href="#${p.id}/${h.id}">${esc(h.textContent)}</a>`).join('');
  $$('.toc nav, .minitoc nav').forEach(x => { x.innerHTML = toc; x.classList.toggle('flat', !hs.some(h => h.tagName === 'H2')); }); if (!toc) $$('.toc, .minitoc').forEach(x => x.remove());
  const at = $$('.toc nav a'); spy?.disconnect?.(); const mark = () => { let k = -1; for (let i = 0; i < hs.length && hs[i].getBoundingClientRect().top < 140; i++) k = i; at.forEach((a, i) => a.classList.toggle('at', i === k)); const a = at[k], nv = $('.toc nav'); if (a && nv && (a.offsetTop < nv.scrollTop + 40 || a.offsetTop > nv.scrollTop + nv.clientHeight - 60)) nv.scrollTop = a.offsetTop - nv.clientHeight / 2; };
  addEventListener('scroll', mark, { passive: true }); spy = { disconnect: () => removeEventListener('scroll', mark) }; mark();
};
// a deep link holds its place while fonts and images load, until the reader moves
const settle = el => {
  const off = new AbortController(), again = () => el.isConnected ? el.scrollIntoView() : off.abort(), o = { signal: off.signal, passive: true };
  document.fonts.addEventListener('loadingdone', again, o); addEventListener('load', again, o);
  for (const t of ['wheel', 'touchstart', 'keydown', 'pointerdown', 'hashchange']) addEventListener(t, () => off.abort(), o);
  setTimeout(() => off.abort(), 4000);
};
const go = (focus) => {
  const [id, a] = decodeURIComponent(location.hash.slice(1)).split('/');
  if (id === 'main') { main.focus(); return; }
  const p = byId[id] || null, same = p && page === p; page = p;
  themePop(false); sheet(null); if ($('.palette').open) $('.palette').close();
  body.classList.toggle('body-home', !p); body.classList.toggle('body-doc', !!p);
  if (!same) { chrome(p); p ? doc(p) : landing(); captures(); recordings(); document.title = p ? p.title + ', vimado docs' : HOME; }
  const el = a && document.getElementById(a);
  if (el) { el.scrollIntoView(); settle(el); } else if (!same) scrollTo(0, 0);
  if (focus) main.focus({ preventScroll: true });
};
addEventListener('hashchange', () => go(true));
document.addEventListener('click', e => {
  const t = e.target, th = t.closest('button[data-set-theme]'), c = t.closest('.copy');
  if (th) { setTheme(th.dataset.setTheme); themePop(false); if (th.closest('#themes')) $('.themebtn').focus(); return; }
  if (c) { navigator.clipboard?.writeText(c.nextElementSibling.textContent).then(() => c.textContent = 'Copied', () => c.textContent = 'Select and copy'); setTimeout(() => c.textContent = 'Copy', 1600); return; }
  if (t.closest('.play')) { const r = t.closest('.rec'); play(r, !r.dataset.on); return; }
  if (t.closest('.max')) gutter(body.classList.contains('nogut'));
  if (!t.closest('#themes, .themebtn')) themePop(false);
  if (!t.closest('#sheet, nav.row')) sheet(null);
});

/* the recording: a still until its moving copy has loaded; it starts by itself only for readers who allow motion */
const still = matchMedia('(prefers-reduced-motion: reduce)');
const play = (rec, on) => {
  const i = $('img', rec), b = $('button', rec); i.dataset.still ||= i.getAttribute('src'); rec.dataset.on = on ? '1' : ''; b.textContent = on ? 'Stop the recording' : 'Play the recording';
  if (!on) { i.src = i.dataset.still; return; }
  const m = new Image(); m.onload = () => { if (rec.dataset.on) i.src = m.src; }; m.onerror = () => play(rec, false); m.src = i.dataset.play;
};
const recordings = () => {
  const rec = $('.rec'); if (!rec || still.matches || !window.IntersectionObserver) return;
  const watch = () => { const o = new IntersectionObserver(e => { if (e.some(x => x.isIntersecting)) { o.disconnect(); if (rec.dataset.on === undefined) play(rec, true); } }, { threshold: .4 }); o.observe(rec); };
  document.readyState === 'complete' ? watch() : addEventListener('load', watch, { once: true });
};

/* the palette */
const strip = h => { const d = document.createElement('div'); d.innerHTML = h.replace(/<\/(p|li|td|th|h\d|pre|dd|dt)>/g, ' $&'); $$('.copy', d).forEach(x => x.remove()); return d; };
let IDX;
const index = () => IDX ||= (() => {
  const dev = [], page = [], knob = [], key = [], head = [], text = [];
  for (const p of pages) {
    const l = lines.findIndex(x => x.id === p.line) + 1, d = strip(p.html);
    if (p.line === 'dev') { const x = d.textContent.replace(/\s+/g, ' '); dev.push({ g: p.label, t: p.adr ? `${p.adr.n} ${p.title}` : p.title, s: p.adr ? (p.adr.sup ? `superseded, read ${p.adr.sup}` : p.adr.status) : p.lead, e: 'dev', h: p.id, x, adr: !!p.adr }); continue; }
    page.push({ g: p.label, t: p.title, s: p.lead.replace(/<[^>]+>/g, ''), e: `${l} ${lines[l - 1].name}`, h: p.id });
    $$('h2[id], h3[id]', d).forEach(h => { if (p.id !== 'customize-knobs' && !h.closest('.ent')) head.push({ g: '#', t: h.textContent.trim(), e: p.title, h: p.id + '/' + h.id }); });
    if (p.line === 'keys' && p.kind === 'ref') $$('.ent', d).forEach(s => $$('tbody tr', s).forEach(r => { const c = r.children; key.push({ g: '⌨', t: c[0].textContent.trim(), s: c[c.length - 1].textContent.trim(), e: $('h2', s).textContent.toLowerCase(), h: p.id + '/' + $('h2', s).id }); }));
    if (p.kind !== 'ref') text.push({ p, x: d.textContent.replace(/\s+/g, ' ') });
  }
  const kd = strip(byId['customize-knobs'].html); $$('.ent', kd).forEach(s => { const n = $('h2', s).id, c = $(':scope > p:not(.toguide)', s); knob.push({ g: '=', t: n, s: c.className === 'gap' ? '' : c.textContent, e: knobs[n], h: 'customize-knobs/' + n }); });
  return { dev, page, knob, key, head, text };
})();
const score = (r, q) => { const t = r.t.toLowerCase(), s = (r.s || '').toLowerCase(); if (t === q) return 100; if (t.startsWith(q)) return 80 - t.length / 40; const i = t.indexOf(q); if (i >= 0) return 60 - i / 10; const ws = q.split(/\s+/); if (ws.every(w => (t + ' ' + s).includes(w))) return s.startsWith(q) ? 65 : s.includes(q) ? 40 : 30; return 0; };
const hit = (t, q) => { const i = t.toLowerCase().indexOf(q); return q && i >= 0 ? esc(t.slice(0, i)) + '<mark>' + esc(t.slice(i, i + q.length)) + '</mark>' + esc(t.slice(i + q.length)) : esc(t); };
const DEV = 'dev, for working on vimado';
const find = q => {
  const I = index(); q = q.trim().toLowerCase();
  if (!q) return [['pages', I.page], [DEV, I.dev.filter(x => !x.adr)]];
  const top = (l, n) => { const r = l.map(x => [score(x, q), x]).filter(x => x[0]).sort((a, b) => b[0] - a[0]).map(x => x[1]); return Object.assign(r.slice(0, n), { all: r.length }); };
  const tx = I.text.map(({ p, x }) => { const i = x.toLowerCase().indexOf(q); return i < 0 ? null : { n: x.toLowerCase().split(q).length, g: p.label, t: p.title, s: '…' + x.slice(Math.max(0, i - 12), i + 110), e: 'text', h: p.id }; }).filter(Boolean).sort((a, b) => b.n - a.n);
  const th = 'theme '.startsWith(q) || THEMES.some(([s, l]) => l.some(([n]) => `${s}-${n}`.includes(q))) ? THEMES.flatMap(([s, l]) => l.map(([n]) => ({ g: '◐', t: `${s}-${n}`, s: '', e: 'show this site in it', theme: `${s}-${n}` }))).filter(x => 'theme '.startsWith(q) || x.t.includes(q)) : [];
  const S = [['config keys', top(I.knob, 4)], ['pages', top(I.page, 4)], ['sections', top(I.head, 4)], ['keybindings', top(I.key, 4)], ['themes', th], ['in the text', Object.assign(tx.slice(0, 4), { all: tx.length })]].filter(s => s[1].length);
  const dq = q.replace(/^adr\s*0*/, '') || q, dv = I.dev.map(r => { const w = r.adr && /^\d+$/.test(dq) && +dq === +r.t.slice(0, 4) ? 100 : score({ t: r.t, s: r.s }, q); if (w) return [w, r]; const i = r.x.toLowerCase().indexOf(q); return i < 0 ? [0] : [1 + Math.min(20, r.x.toLowerCase().split(q).length) / 2, { ...r, s: (/^superseded/.test(r.s) ? r.s + '. ' : '') + '…' + r.x.slice(Math.max(0, i - 12), i + 110) }]; }).filter(x => x[0]).sort((a, b) => b[0] - a[0]).map(x => x[1]);
  const last = dv.length ? [[DEV, Object.assign(dv.slice(0, 5), { all: dv.length })]] : [];
  const best = s => score(s[1][0], q); return [...S.slice(0, -1).sort((a, b) => Math.floor(best(b) / 20) - Math.floor(best(a) / 20)), ...S.slice(-1), ...last];
};
const pal = $('.palette'), q = $('#q'), list = $('#plist'); let sel = 0;
const paint = () => {
  const s = find(q.value), k = q.value.trim().toLowerCase(); let n = 0, all = 0;
  list.innerHTML = s.map(([t, r]) => { all += r.all ?? r.length; return `<div role="group" aria-label="${t}"><div class="psec"><span>${t}</span><span>${r.all > r.length ? `${r.length} of ${r.all}` : r.length}</span></div>` + r.map(x => `<a class="prow" role="option" id="o${n++}" tabindex="-1" ${x.theme ? `href="#" data-theme-row="${x.theme}"` : `href="#${x.h}"`}><span class="g" aria-hidden="true">${esc(x.g)}</span><span><b>${hit(x.t, k)}</b>${x.s ? `<small>${hit(x.s, k)}</small>` : ''}</span><span class="end">${esc(x.e || '')}</span></a>`).join('') + '</div>'; }).join('') || `<p class="pnone">Nothing matches “${esc(q.value)}”. Try a config key such as <b>gutter</b>, or a key such as <b>dd</b>.</p>`;
  $('#pcount').textContent = all === 1 ? '1 match' : `${all} matches`; pick(0, true);
};
const pick = (i, reset) => { const o = $$('.prow', list); if (!o.length) { q.removeAttribute('aria-activedescendant'); return; } sel = (i + o.length) % o.length; o.forEach((x, k) => x.setAttribute('aria-selected', k === sel)); q.setAttribute('aria-activedescendant', o[sel].id); reset ? list.scrollTop = 0 : o[sel].scrollIntoView({ block: 'nearest' }); };
const openPal = (v = '') => { if (!pal.open) pal.showModal(); q.value = v; paint(); q.focus(); };
q.oninput = paint;
pal.onkeydown = e => {
  if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); pick(sel + (e.key === 'ArrowDown' ? 1 : -1)); }
  if (e.key === 'Enter' && e.target === q) { e.preventDefault(); $$('.prow', list)[sel]?.click(); }
};
list.onclick = e => { const r = e.target.closest('.prow'); if (!r) return; if (r.dataset.themeRow) { e.preventDefault(); setTheme(r.dataset.themeRow); pal.close(); } else if (r.getAttribute('href') === location.hash) { pal.close(); go(); } };
pal.onclick = e => { if (e.target === pal) pal.close(); }; $('.pclose').onclick = () => pal.close(); $('.search').onclick = () => openPal();

/* page keys: optional, off in "insert", never with a modifier */
let keysOn = store.get('keys') !== '0', pend = '', pt;
const kd = $('.keysdlg'), setKeys = on => { keysOn = on; store.set('keys', on ? '1' : '0'); $('.modechip span').textContent = on ? 'normal' : 'insert'; $('.modechip').setAttribute('aria-pressed', on); $('.keysoff').textContent = on ? 'Turn page keys off' : 'Turn page keys on'; };
$('.modechip').onclick = () => kd.showModal(); $('.keysoff').onclick = () => setKeys(!keysOn); $('.keysclose').onclick = () => kd.close();
addEventListener('keydown', e => {
  if (e.key === 'Escape') { if (!$('#themes').hidden) { themePop(false); $('.themebtn').focus(); } sheet(null); return; }
  if (!keysOn || e.defaultPrevented || e.ctrlKey || e.altKey || e.metaKey || $('dialog[open]') || /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return;
  const k = e.key; if (k.length !== 1) return;
  pend += k; clearTimeout(pt); pt = setTimeout(() => pend = '', 900);
  const n = pages.indexOf(page), l = lines.findIndex(x => x.id === page?.line), to = id => { if (id) location.hash = id; }, m = pend.match(/^(\d)G$/);
  const act = { ':': () => openPal(), '/': () => openPal(), '?': () => kd.showModal(), w: () => to(pages[n + 1]?.id), b: () => to(n > 0 ? pages[n - 1].id : 'home'), j: () => scrollBy(0, 80), k: () => scrollBy(0, -80), J: () => to(lines[l + 1] && first(lines[l + 1].id)), K: () => to(l > 0 ? first(lines[l - 1].id) : 'home'), Zb: () => page && gutter(body.classList.contains('nogut')) };
  if (m) act[pend] = () => to(lines[m[1] - 1] && first(lines[m[1] - 1].id));
  if (act[pend]) { e.preventDefault(); act[pend](); pend = ''; } else if (!/^(\d|Z)$/.test(pend)) pend = '';
});

/* the landing desktop: lines are tags, words are windows */
const code = s => `<pre>${s}</pre>`, CUR = '<i class="cursor"></i>';
const bar = (n, v) => `${n}[<span class="s">${'|'.repeat(v)}</span>${' '.repeat(20 - v)}]`;
const WIN = {
  nvim: { l: 'vi', n: 'nvim · config.lua', h: code(`<span class="c">-- ~/.config/vimado/config.lua</span>\n<b>return</b> {\n  theme = <span class="s">"manga-yoru"</span>,\n  keyhint = <b>true</b>,\n  minimap = { labels = {\n    { class = <span class="s">"firefox"</span>, name = <span class="s">"GitHub"</span>, label = <span class="s">"GH"</span> },\n  } },\n}\n${CUR}`) },
  sh: { l: '$', n: '~/vimado', h: code(`$ git clone ${repo}.git vimado &amp;&amp; cd vimado\n$ ./install.sh\n$ ${CUR}`) },
  htop: { l: 'ht', n: 'htop', h: code([['0', 6], ['1', 13], ['2', 4], ['3', 9]].map(x => bar(...x)).join('\n')) },
  firefox: { l: 'f', n: 'firefox', inset: 1, h: '<div><strong>vimado docs</strong>A GUI window sits in a tone mat, like a photo in a manga page. Terminals fill their tile.</div>' },
  ssh: { l: '@g', n: 'ssh garden', h: code(`$ ssh garden\n<span class="bl">garden</span> ~ $ ${CUR}`) },
  notes: { l: 'vi', n: 'nvim · notes.md', h: code(`# lines are tags\n# words are windows\n\n- dd cuts a line, p puts it back\n- u undoes it\n${CUR}`) },
};
const start = () => ({ L: [['nvim', 'sh', 'htop'], ['firefox', 'ssh'], ['notes']], y: 0, x: 0, reg: null });
let D = start(), U = [], dp = '', say = 'Three lines, six windows. Click a number, a piece or a window, or focus the desktop and type.';
const plural = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`;
const run = k => {
  const { L } = D, ln = () => L[D.y], snap = () => U.push(JSON.stringify(D)), clamp = () => { D.y = Math.max(0, Math.min(D.y, L.length - 1)); D.x = Math.max(0, Math.min(D.x, ln().length - 1)); };
  const m = k.match(/^(\d)G$/), name = () => ln()[D.x] ? WIN[ln()[D.x]].n : 'an empty line';
  if (k === 'j' || k === 'k') { D.y += k === 'j' ? 1 : -1; clamp(); D.x = 0; say = `${k}: line ${D.y + 1} of ${L.length}. Each line is a tag, with its own windows.`; }
  else if (k === 'w' || k === 'b') { if (k === 'w') { if (D.x < ln().length - 1) D.x++; else if (D.y < L.length - 1) { D.y++; D.x = 0; } } else if (D.x > 0) D.x--; else if (D.y > 0) { D.y--; D.x = ln().length - 1; } clamp(); say = `${k}: ${name()}. Windows are words, so ${k} runs on across lines.`; }
  else if (k === 'h' || k === 'l') { D.x += k === 'l' ? 1 : -1; clamp(); say = `${k}: ${name()}. h and l stay on the line.`; }
  else if (m || k === 'G' || k === 'gg') { D.y = m ? m[1] - 1 : k === 'G' ? L.length - 1 : 0; clamp(); D.x = 0; say = `${k}: line ${D.y + 1}.`; }
  else if (k === 'dd' || k === 'x') {
    if (!ln().length) { say = 'Nothing here to cut. p puts the register back.'; return draw(); }
    snap(); if (k === 'dd') { const c = L.splice(D.y, 1)[0]; D.reg = { line: c }; if (!L.length) L.push([]); say = `dd: the line is cut, with ${plural(c.length, 'window')}. They hide in a register and never close. p puts them back.`; }
    else { const c = ln().splice(D.x, 1); D.reg = { win: c }; if (!ln().length && L.length > 1) L.splice(D.y, 1); say = `x: ${WIN[c[0]].n} is cut, not closed. p puts it back after the focused window.`; } clamp();
  }
  else if (k === 'p') {
    if (!D.reg) { say = 'p: the register is empty. Cut something first with dd or x.'; return draw(); }
    if (D.reg.line) { snap(); if (!ln().length) L[D.y] = [...D.reg.line]; else L.splice(++D.y, 0, [...D.reg.line]); D.x = 0; say = 'p: the line is back, below the one you were on.'; } else { snap(); ln().splice(ln().length ? D.x + 1 : 0, 0, ...D.reg.win); if (ln().length > 1) D.x++; say = 'p: the window is back, after the focused one.'; }
    D.reg = null;
  }
  else if (k === 'u') { if (U.length) { D = JSON.parse(U.pop()); say = 'u: undone.'; } else say = 'u: nothing to undo.'; }
  draw();
};
const draw = () => {
  const d = $('.desk'); if (!d) return; const { L, y, x } = D, ln = L[y], c = WIN[ln[x]];
  $('.dgut', d).innerHTML = L.map((r, i) => `<div class="dl${i === y ? ' on' : ''}"><button type="button" data-y="${i}" aria-label="Line ${i + 1}">${i + 1}</button><span class="pcs">${r.map((w, j) => `<button type="button" class="piece${j ? '' : ' master'}${i === y && j === x ? ' on' : ''}" data-y="${i}" data-x="${j}" aria-label="${esc(WIN[w].n)}, line ${i + 1}">${esc(WIN[w].l)}</button>`).join('')}</span></div>`).join('');
  $('.dcorner', d).innerHTML = mark();
  $('.dbar', d).innerHTML = `<span class="dm">${mark()}</span><span class="cur">${y + 1} ${ln.length ? esc(ln[0] === 'notes' ? 'nvim' : ln[0]) : ''}</span><span class="md"><span>normal</span></span>` + ln.map((w, j) => `<button type="button" class="t${j === x ? ' on' : ''}" data-y="${y}" data-x="${j}">${esc(WIN[w].n)}</button>`).join('') + `<span class="ck">${String(new Date().getHours()).padStart(2, 0)}:${String(new Date().getMinutes()).padStart(2, 0)}</span>`;
  $('.dstage', d).innerHTML = ln.length ? `<div class="tiles n${ln.length}" style="--r:${Math.max(1, ln.length - 1)}">${ln.map((w, j) => `<div class="win${j === x ? ' on' : ''}${WIN[w].inset ? ' inset' : ''}" data-y="${y}" data-x="${j}">${WIN[w].h}</div>`).join('')}</div>` : nahui() ? '<div class="empty"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M22 12H16L14 15H10L8 12H2M5.5 5L2 12V19H22V12L18.5 5Z"/></svg><b>Nothing here yet.</b><span>p puts the register back</span></div>' : '<div class="sfx">SHIIN<small>シーン</small></div>';
  $('.say').textContent = say;
};
const landing = () => {
  main.className = 'landing';
  const T = [['j k', 'next, previous line'], ['w b', 'next, previous window'], ['dd', 'cut the line'], ['x', 'cut the window'], ['p', 'put it back'], ['u', 'undo']];
  main.innerHTML = `<section class="wrap hero"><div><h1>A window manager that edits like vim and looks like manga</h1><p>vimado (vi + 窓, <i>mado</i>, a window) runs on AwesomeWM 4.3. Your desktop is a document: each tag is a line, and the windows on it are its words.</p></div>
  <div><div class="code"><button type="button" class="copy">Copy</button><pre tabindex="0"><code>git clone ${repo}.git vimado &amp;&amp; cd vimado\n./install.sh</code></pre></div><div class="acts"><a class="btn pri" href="#start-install">Install vimado</a><a class="btn" href="#start-first">First steps</a></div>${home.released ? '' : '<p class="tut"><b>vimado is not released yet.</b> There is no package or download: install it from a checkout, as above.</p>'}<p class="tut"><a href="#start-try">Try it first</a>: from the checkout, <code>bin/vimado-tutor</code> teaches the keys in a window on the desktop you have now. It installs nothing. It needs Xephyr, xterm and awesome.</p></div></section>
  <section class="wrap sect film"><div>${home.demo}</div><div><h2>Edit your desktop</h2><p><span class="kbd">dip</span> cuts a paragraph, here three tags with six windows. <span class="kbd">p</span> puts it back somewhere else, and <span class="kbd">u</span> undoes.</p><p><span class="kbd">2x</span> cuts two windows, and <span class="kbd">.</span> repeats it.</p><p><a href="#keys-normal">Normal mode</a> has the motions, counts and operators.</p></div></section>
  <section class="wrap sect" aria-label="Try vimado"><h2>Try it here</h2><div class="desk" tabindex="0" role="group" aria-label="A small vimado desktop. Keys: j, k, w, b, d d, x, p, u."><div class="dcorner"></div><div class="dbar"></div><div class="dgut"></div><div class="dstage"></div></div>
  <div class="try">${T.map(([k, t]) => k.includes(' ') ? `<button type="button" data-run="${k[0]}" aria-label="${k[0]}: ${t.replace(', previous', '')}"><span class="kbd">${k[0]}</span></button><button type="button" data-run="${k[2]}" aria-label="${k[2]}: ${t.replace('next, ', '')}"><span class="kbd">${k[2]}</span>${t}</button>` : `<button type="button" data-run="${k}"><span class="kbd">${k}</span>${t}</button>`).join('')}</div><p class="say" role="status"></p></section>
  <section class="wrap sect two"><div><h2>What vim words mean here</h2><div class="tw"><table class="c2"><thead><tr><th scope="col">in vim</th><th scope="col">in vimado</th></tr></thead><tbody>${[['a line', 'a tag. A screen starts with one and grows; a line goes when it empties'], ['a word', 'a window'], ['a paragraph', 'a run of lines in one ink'], ['a register', 'windows you cut or copied: <code>"a</code> names one'], ['a mark', 'a window you can jump back to: <code>ma</code>, then <code>\'a</code>'], ['a macro', 'recorded keys: <code>qa</code>, then <code>@a</code>']].map(r => `<tr><td>${r[0]}</td><td>${r[1]}</td></tr>`).join('')}</tbody></table></div><p>You start in insert mode, where keys go to your apps. <span class="kbd">mod</span> <span class="kbd">;</span> switches to normal mode, where <span class="kbd">?</span> searches the keys. A global key is <b>mod</b> plus its normal-mode key. <a href="#start-first">First steps</a></p></div>
  <div><h2>What you get</h2><dl class="gets"><dt>A gutter that maps the desktop</dt><dd>One row per line, one piece per window. <a href="#customize-gutter">Gutter</a></dd><dt>One palette for everything</dt><dd>Apps, commands, keybindings, open windows and lines in one search. <a href="#keys-popups">Popups</a></dd><dt>Twelve themes in two skins</dt><dd>manga is the default, nahui the calm one. Kitty, GTK and, if you opt in, Qt 6 follow the same tokens. <a href="#themes-themes">Themes</a></dd><dt>Agents, if you want them</dt><dd>Over MCP, in permission tiers, with no eval. Off by default. <a href="#ai-mcp">MCP setup</a></dd><dt>Wayland, best effort</dt><dd>The same config runs on somewm 2.1.0 and later. <a href="#start-wayland">somewm</a></dd></dl></div></section>
  <section class="wrap sect film skins"><div>${home.shot}</div><div><h2>Two skins</h2><p>If the manga look is too much, set <code>theme = "nahui-midnight"</code>: the same desktop and keys in a calm, dense dark skin.</p><p class="acts"><button type="button" class="btn" data-set-theme="nahui-midnight">Show this site in nahui-midnight</button><button type="button" class="btn" data-set-theme="manga-kami">In manga-kami</button></p><p><a href="#themes-themes">All twelve themes</a></p></div></section>
  <section class="wrap sect"><h2>The docs, line by line</h2><div class="docmap">${lines.map((l, i) => `<div><h3><b>${i + 1}</b>${l.name}</h3><ul>${of(l.id).map(p => `<li><a href="#${p.id}">${piece(p).replace('<span', '<span aria-hidden="true"')}${esc(p.title)}</a></li>`).join('')}</ul></div>`).join('')}</div><p style="margin:14px 0 0;font-size:16px">A piece with a solid top is generated reference. The rest are guides.</p></section>
  <footer class="foot"><div class="wrap"><span>MIT licensed. Fonts under SIL OFL 1.1, Permanent Marker under Apache 2.0.</span><a href="${repo}">Source</a><a href="https://awesomewm.org">AwesomeWM</a><a href="#start-vimado">What vimado is</a></div></footer>`;
  draw();
};
main.addEventListener('click', e => {
  const r = e.target.closest('[data-run]'), c = e.target.closest('.desk [data-y]');
  if (r) run(r.dataset.run);
  else if (c) { D.y = +c.dataset.y; D.x = +(c.dataset.x || 0); say = c.dataset.x === undefined ? `Line ${D.y + 1}. In vimado: mod+${D.y + 1}, or ${D.y + 1}G in normal mode.` : `${WIN[D.L[D.y][D.x]].n} has the focus.`; draw(); $('.desk').focus({ preventScroll: true }); }
});
main.addEventListener('keydown', e => {
  if (!e.target.closest('.desk') || e.ctrlKey || e.altKey || e.metaKey || e.key.length !== 1 || ':/?'.includes(e.key) || e.key === ' ') return;
  dp += e.key; if (/^(\d|d|g)$/.test(dp)) { e.preventDefault(); return; }
  if (/^([jkwbhlxpuG]|dd|gg|\dG)$/.test(dp)) { e.preventDefault(); const k = dp, back = e.target !== $('.desk'); dp = ''; run(k); if (back) $('.desk').focus({ preventScroll: true }); } else { dp = ''; e.preventDefault(); }
});

/* boot */
setTheme(($(`[data-set-theme="${store.get('theme')}"]`) && store.get('theme')) || (matchMedia('(prefers-color-scheme: dark)').matches ? 'manga-yoru' : 'manga-kami'), false);
gutter(store.get('gutter') !== '0'); setKeys(keysOn); go();
}
