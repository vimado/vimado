"""Small GFM subset -> HTML, enough for vimado's docs."""

REPO = 'https://github.com/vimado/vimado'  # the one place for the project's host
import re, html

esc = lambda s: html.escape(s, quote=False)


def slug(t):
    t = re.sub(r'<[^>]+>', '', t)
    t = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', t).replace('`', '')
    return re.sub(r'\s', '-', re.sub(r'[^\w\s-]', '', t.lower()).strip())


class MD:
    def __init__(self, link, image):
        self.link, self.image = link, image

    def inline(self, s):
        keep = []

        def hold(h):
            keep.append(h)
            return f'\x00{len(keep) - 1}\x00'

        def code(m):
            c = m.group(2)
            if len(c) > 2 and c[0] == c[-1] == ' ' and c.strip():
                c = c[1:-1]
            return hold('<code>' + esc(c.replace('\\|', '|')) + '</code>')

        s = re.sub(r'(?<!`)(`+)(?!`)(.+?)(?<!`)\1(?!`)', code, s, flags=re.S)
        s = re.sub(r'<!--.*?-->', '', s, flags=re.S)
        s = re.sub(r'<a id="([\w-]+)"></a>', lambda m: hold(f'<span id="{m[1]}"></span>'), s)
        s = re.sub(r'</?(sub|br|img)[^>]*>', '', s)
        s = esc(s)
        s = re.sub(r'!\[([^\]]*)\]\(([^)]+)\)', lambda m: hold(self.image(m[1], m[2])), s)

        def a(m):
            h = self.link(m[2])
            if h is None:  # a private address: keep the words
                return m[1]
            ext = ' class="ext"' if h.startswith('http') else ''
            return (
                hold(f'<a href="{html.escape(h)}"{ext}>')
                + (hold(m[1]) if re.fullmatch(r'ADR \d{4}', m[1]) else m[1])
                + hold('</a>')
            )

        s = re.sub(r'\[((?:[^\[\]]|\[[^\]]*\])*)\]\(([^)\s]+)\)', a, s)
        s = re.sub(r'(?<![\w/&])#(\d{2,4})\b', lambda m: hold(f'<span class="ref">#{m[1]}</span>'), s)
        s = re.sub(r'\bADR (\d{4})\b', r'<a class="ref" href="#dev-adr-\1">ADR \1</a>', s)
        s = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', s, flags=re.S)
        s = re.sub(r'(?<![\w*])\*(?!\s)([^*]+?)\*(?![\w*])', r'<em>\1</em>', s)
        for _ in range(3):
            s = re.sub(r'\x00(\d+)\x00', lambda m: keep[int(m[1])], s)
        return s

    def hl(self, src, lang):
        cm = (
            r'--[^\n]*'
            if lang == 'lua'
            else (r'(?<!\S)#[^\n]*' if lang in ('bash', 'sh', 'console', 'ini', 'toml') else None)
        )
        if not cm:
            return esc(src)
        kw = (
            r'\b(?:local|function|return|end|if|then|else|for|in|do|nil|true|false|not|and|or|require)\b'
            if lang == 'lua'
            else r'(?!x)x'
        )
        out, i = [], 0
        for m in re.finditer(rf'(?P<s>"[^"\n]*"|\'[^\'\n]*\')|(?P<c>{cm})|(?P<k>{kw})', src):
            out.append(esc(src[i : m.start()]))
            out.append(f'<span class="{m.lastgroup}">{esc(m[0])}</span>')
            i = m.end()
        return ''.join(out) + esc(src[i:])

    def row(self, l):
        l = l.strip().strip('|') if not l.strip().endswith('\\|') else l.strip()[1:]
        cells, cur, tick, i = [], '', False, 0
        while i < len(l):
            c = l[i]
            if c == '`':
                tick = not tick
            if c == '\\' and l[i + 1 : i + 2] == '|':
                cur += '\\|' if tick else '|'
                i += 2
                continue
            if c == '|':
                cells.append(cur)
                cur = ''
            else:
                cur += c
            i += 1
        return [x.strip() for x in cells + [cur]]

    def blocks(self, lines):
        out, i, n = [], 0, len(lines)
        li = re.compile(r'^(\s*)([-*]|\d+\.)\s+(.*)$')
        while i < n:
            l = lines[i]
            if not l.strip() or l.strip().startswith('<!--') or re.match(r'\s*<(br|img)\b', l) and 'alt' not in l:
                i += 1
                continue
            m = re.match(r'^(\s*)```(\w*)', l)
            if m:
                ind, j = len(m[1]), i + 1
                while j < n and not lines[j].strip().startswith('```'):
                    j += 1
                src = '\n'.join(x[ind:] for x in lines[i + 1 : j])
                i = j + 1
                out.append(
                    f'<div class="code"><button type="button" class="copy">Copy</button><pre tabindex="0"><code>{self.hl(src, m[2])}</code></pre></div>'
                )
                continue
            m = re.match(r'^(#{1,4})\s+(.*)$', l)
            if m:
                k = len(m[1])
                out.append(f'<h{k} id="{slug(m[2])}">{self.inline(m[2])}</h{k}>')
                i += 1
                continue
            if l.lstrip().startswith('|') and i + 1 < n and re.match(r'^\s*\|[\s:|-]+\|?\s*$', lines[i + 1]):
                head, j, rows = self.row(l), i + 2, []
                while j < n and lines[j].lstrip().startswith('|'):
                    rows.append(self.row(lines[j]))
                    j += 1
                i = j
                th = ''.join(f'<th scope="col">{self.inline(c)}</th>' for c in head)
                pic = any('![' in c for r in rows for c in r)
                body = ''.join('<tr>' + ''.join(f'<td>{self.inline(c)}</td>' for c in r) + '</tr>' for r in rows)
                if pic and not any(head):  # a table of nothing but screenshots becomes figures
                    figs = []
                    for k, r in enumerate(rows):
                        if not any('![' in c for c in r):
                            continue
                        under = rows[k + 1] if k + 1 < len(rows) else []
                        if not under or any('![' in c for c in under):  # no caption row: the alt text says it
                            under = [re.sub(r'.*?!\[([^\]]*)\].*', r'\1', c) for c in r]
                        figs += [
                            f'<figure>{self.inline(x)}<figcaption>{self.inline(y)}</figcaption></figure>'
                            for x, y in zip(r, under)
                            if x
                        ]
                    out.append('<div class="shots">' + ''.join(figs) + '</div>')
                    continue
                cls = f'c{len(head)}'
                out.append(
                    f'<div class="tw"><table class="{cls}">'
                    + (f'<thead><tr>{th}</tr></thead>' if any(head) else '')
                    + f'<tbody>{body}</tbody></table></div>'
                )
                continue
            m = li.match(l)
            if m:
                base, tag, items = len(m[1]), 'ol' if m[2][0].isdigit() else 'ul', []
                while i < n:
                    m = li.match(lines[i])
                    if not m or len(m[1]) != base:
                        break
                    w = len(m[1]) + len(m[2]) + 1
                    item = [m[3]]
                    i += 1
                    while i < n:
                        x = lines[i]
                        if x.strip():
                            d = len(x) - len(x.lstrip())
                            if d <= base and (li.match(x) or not item[-1].strip() or re.match(r'^(#|```|\|)', x)):
                                break
                            item.append(x[min(d, w) :])
                        else:
                            k = i
                            while k < n and not lines[k].strip():
                                k += 1
                            if k >= n or len(lines[k]) - len(lines[k].lstrip()) <= base:
                                break
                            item.append('')
                        i += 1
                    while (
                        i < n
                        and not lines[i].strip()
                        and i + 1 < n
                        and li.match(lines[i + 1])
                        and len(li.match(lines[i + 1])[1]) == base
                    ):
                        i += 1
                    h = self.blocks(item)
                    items.append(
                        '<li>'
                        + (
                            h[3:-4]
                            if h.startswith('<p>') and h.count('<p>') == 1 and h.endswith('</p>')
                            else re.sub(r'^<p>(.*?)</p>', r'\1', h, count=1, flags=re.S)
                        )
                        + '</li>'
                    )
                out.append(f'<{tag}>' + ''.join(items) + f'</{tag}>')
                continue
            if l.lstrip().startswith('>'):
                q = []
                while i < n and lines[i].lstrip().startswith('>'):
                    q.append(re.sub(r'^\s*>\s?', '', lines[i]))
                    i += 1
                out.append('<blockquote>' + self.blocks(q) + '</blockquote>')
                continue
            p = []
            while (
                i < n
                and lines[i].strip()
                and not re.match(r'^\s*(```|#{1,4}\s|\||>|<!--)', lines[i])
                and not (p and li.match(lines[i]))
            ):
                p.append(lines[i].strip())
                i += 1
            if not p:
                p = [lines[i].strip()]
                i += 1
            t = '\n'.join(p)
            if t:
                out.append(f'<p>{self.inline(t)}</p>')
        return '\n'.join(out)
