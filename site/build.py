"""Builds the docs site from the checkout it sits in. See README.md."""

import base64
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageSequence

import adrs
import contrast
from md import MD, REPO, esc, slug

ADR = adrs.load()
H = Path(__file__).resolve().parent
R = H.parent  # the checkout: its docs are the site's text
SRCDIR = H / 'src'
OUT = H / 'out'
PAGE = ('index.html', '404.html', 'site.css', 'site.js')  # the hand-written files
TOKENS = json.loads(adrs.git('show', 'origin/docs/vimado-design:tokens.json'))
shutil.rmtree(OUT, ignore_errors=True)
OUT.mkdir()
DOCS = {
    'README': 'README.md',
    'INSTALL': 'INSTALL.md',
    **{k: f'docs/{k}.md' for k in 'CUSTOMIZING KEYBINDINGS THEMES API mcp ai MIGRATING ASSETS CREDITS'.split()},
}
DOCS['CONTRIBUTING'] = 'CONTRIBUTING.md'
DOCS |= {k: f'docs/{k}.md' for k in ('MAKE', 'BENCHMARKS', 'somewm-tests', 'MAINTAINING')}
src = {k: (R / v).read_text() for k, v in DOCS.items()}


def sections(text):
    """[(level, title, lines)] cut at every heading outside a fence; level 0 = the intro."""
    out, cur, fence = [], (0, '', []), False
    for l in text.split('\n'):
        if l.lstrip().startswith('```'):
            fence = not fence
        m = None if fence else re.match(r'^(#{1,4}) (.*)', l)
        if m:
            out.append(cur)
            cur = (len(m[1]), m[2], [])
        else:
            cur[2].append(l)
    return out + [cur]


# from the first numbered section on: no doc has to remember to drop the notice
RELEASED = bool(re.search(r'^## \d+\.\d+', (R / 'CHANGELOG.md').read_text(), re.M))
SEC = {k: sections(v) for k, v in src.items()}
used = set()


class Part(str):
    """Markdown that remembers its doc and the headings it took: [(slug, has its own anchor)]."""


def part(text, doc, heads):
    t = Part(text)
    t.doc = doc
    t.heads = heads
    return t


def sec(doc, title, sub=True, level=None):
    """A section as Markdown, with its subsections; its heading becomes ##."""
    heads = [(slug(title), True)]
    ss = SEC[doc]
    i = next(i for i, s in enumerate(ss) if s[1] == title)
    lv = ss[i][0]
    d = (level or 2) - lv
    out = ['#' * (lv + d) + ' ' + title] + ss[i][2]
    used.add((doc, title))
    for s in ss[i + 1 :]:
        if s[0] <= lv or not sub:
            break
        out += ['#' * (s[0] + d) + ' ' + s[1]] + s[2]
        used.add((doc, s[1]))
        heads.append((slug(s[1]), True))
    return part('\n'.join(out), doc, heads)


def body(doc, title):
    used.add((doc, title))
    return part('\n'.join(next(s for s in SEC[doc] if s[1] == title)[2]), doc, [(slug(title), False)])


def whole(doc):
    """A doc that is a page of its own: its intro and every ## section."""
    return [body(doc, s[1]) if s[0] == 1 else sec(doc, s[1]) for s in SEC[doc] if s[0] in (1, 2)]


# CUSTOMIZING: every top-level "- `key`" bullet is one knob
def bullets(doc, title):
    pre, items, fence = [], [], False
    for l in next(s for s in SEC[doc] if s[1] == title)[2]:
        if re.match(r'^- ', l) and not fence:
            items.append([l[2:]])
        elif items:
            items[-1].append(l[2:] if l.startswith('  ') else l)
        else:
            pre.append(l)
        if l.lstrip().startswith('```'):
            fence = not fence
    used.add((doc, title))
    return '\n'.join(pre), ['\n'.join(x).rstrip() for x in items]


KN = {}
for t in [
    'Core',
    'Lines',
    'Wallpaper modes',
    'Wallpaper SFX',
    'Flavor toggles',
    'vimado AI',
    'MCP',
    'dmenu',
    'Keys',
    'Modal layer',
]:
    pre, items = bullets('CUSTOMIZING', t)
    KN[t] = (pre, items)
INDEX, pages = [], []


def pick(sect, *names):
    """Knob entries of a section, by the key that opens the bullet (or its first words)."""
    out = []
    for n in names:
        b = next((x for x in KN[sect][1] if re.match(rf'^(<a [^>]*></a>)?(\*\*)?\[?`?{re.escape(n)}\b', x)), None)
        assert b, (sect, n)
        picked.add((sect, KN[sect][1].index(b)))
        out.append(('knob', b))
    return out


picked = set()
ALL = lambda sect: [('knob', b) for i, b in enumerate(KN[sect][1]) if not picked.add((sect, i))]

LINES = [
    ('start', 'start'),
    ('keys', 'keys'),
    ('customize', 'customize'),
    ('themes', 'themes'),
    ('api', 'api'),
    ('ai', 'ai/mcp'),
    ('dev', 'dev'),
]


def page(line, pid, label, title, lead, *parts, kind='guide', gen='', ref=()):
    pages.append(
        dict(
            line=line,
            id=f'{line}-{pid}',
            label=label,
            title=title,
            lead=lead,
            parts=parts,
            kind=kind,
            gen=gen,
            ref=list(ref),
            keys=[],
        )
    )


GEN = {}


def cutgen(t):
    """Generated key tables leave the guide; a link to the reference takes their place."""

    def f(m):
        GEN[m[1]] = m[2].strip()
        return f'\n[Every key in this table is in the reference.](REF#{m[1]})\n'

    return re.sub(r'<!-- gen:keys:(\w+):start -->(.*?)<!-- gen:keys:\1:end -->', f, t, flags=re.S)


src['KEYBINDINGS'] = cutgen(src['KEYBINDINGS'])
SEC['KEYBINDINGS'] = sections(src['KEYBINDINGS'])

page(
    'start',
    'vimado',
    'vi',
    'What vimado is',
    'A window manager that edits like vim and looks like manga.',
    body('README', next(s[1] for s in SEC['README'] if s[0] == 1)),
    sec('README', 'How it works'),
    sec('README', 'Features'),
    sec('README', 'Skins'),
    sec('README', 'Questions and bugs'),
    sec('README', 'License'),
    body('CREDITS', 'Credits'),
)
page(
    'start',
    'try',
    'tr',
    'Try it first',
    'In a window on the desktop you have now, without installing it.',
    sec('README', 'Try it first'),
)
page(
    'start',
    'install',
    'in',
    'Install',
    'As a package for every user of the machine, or from a checkout for yourself.',
    ('unreleased',),
    body('README', 'Install'),
    ('command',),
    *[
        sec('INSTALL', t)
        for t in ('Ways to install', 'Arch (AUR)', 'Ubuntu (.deb)', 'install.sh', 'System-wide')
    ],
    sec('INSTALL', 'Dependencies'),
)
page('start', 'first', 'fi', 'First steps', 'Five things to try first.', sec('README', 'First steps'))
page(
    'start',
    'builds',
    'bu',
    'Awesome builds',
    'Which awesome to run vimado on, and what is tested.',
    body('INSTALL', 'Installing vimado'),
    sec('INSTALL', 'Other awesome builds'),
)
page(
    'start',
    'session',
    'se',
    'Session and autostart',
    'What starts with vimado, and where its environment comes from.',
    sec('INSTALL', 'Autostart'),
    sec('INSTALL', 'Session env'),
    sec('ASSETS', 'Session daemons'),
)
page(
    'start',
    'screens',
    'sc',
    'Tablets and DPI',
    'Touch screens and high-density displays.',
    sec('INSTALL', 'Tablets'),
    sec('INSTALL', 'DPI'),
)
page(
    'start',
    'wayland',
    'wl',
    'Wayland with somewm',
    'The same config as a Wayland compositor, best effort.',
    sec('INSTALL', 'somewm'),
    sec('THEMES', 'somewm (Wayland)'),
)
page(
    'start',
    'vanilla',
    'va',
    'Coming from vanilla awesome',
    'Which stock combos still work, which changed, and a preset that brings them back.',
    sec('KEYBINDINGS', 'Coming from vanilla awesome'),
)
page(
    'start',
    'migrating',
    'mi',
    'Migrating an rc.lua',
    'Move an existing awesome config to vimado.',
    body('MIGRATING', 'Migrating an awesome `rc.lua` to vimado'),
    *[sec('MIGRATING', s[1]) for s in SEC['MIGRATING'] if s[0] == 2],
)
page(
    'start',
    'programs',
    'pr',
    'Fonts and programs',
    'What is bundled, and what each distro calls the rest.',
    body('ASSETS', 'Assets'),
    sec('ASSETS', 'Fonts'),
    sec('ASSETS', 'Other assets'),
    sec('ASSETS', 'Programs'),
)

page(
    'keys',
    'learn',
    'tu',
    'vimado tutor',
    'Learn the keys by doing, in a nested window.',
    sec('KEYBINDINGS', 'vimado tutor'),
)
page(
    'keys',
    'global',
    'gl',
    'One keymap',
    'A global key is mod plus its normal-mode key.',
    body('KEYBINDINGS', 'Keybindings'),
    sec('KEYBINDINGS', 'One source'),
    sec('KEYBINDINGS', 'Global keys'),
)
page(
    'keys',
    'normal',
    'no',
    'Normal mode',
    'The desktop as a vim document: motions, operators, registers.',
    sec('KEYBINDINGS', 'Modal layer', False),
    sec('KEYBINDINGS', 'Normal mode'),
)
page(
    'keys',
    'leaders',
    'le',
    'Leaders and macros',
    'The tag leader, the launch substate, scratchpads and macros.',
    *[sec('KEYBINDINGS', t) for t in ['Tag leader', 'Launch substate', 'Scratchpads', 'Macros']],
)
page(
    'keys',
    'modes',
    'mo',
    'Visual, client, media, pointer',
    'The other four modes, and the hints that show their keys.',
    *[sec('KEYBINDINGS', t) for t in ['Visual mode', 'Client mode', 'Media mode', 'Pointer mode', 'Key hints']],
)
page(
    'keys',
    'popups',
    'po',
    'Mouse and popups',
    'The palette, the layout switcher, the power dialog, and the mouse.',
    sec('KEYBINDINGS', 'Popups'),
    sec('KEYBINDINGS', 'Mouse'),
)

C = 'CUSTOMIZING'
page(
    'customize',
    'config',
    'cf',
    'The config file',
    'Where config.lua lives, how it merges, and every key in it.',
    body(C, 'Customizing vimado'),
    sec(C, 'Config modules'),
    '## Reload and startup code',
    *pick('Core', 'reload_on_save', 'init'),
    sec(C, 'Use as a library'),
)
page(
    'customize',
    'terminal',
    'te',
    'Terminal and apps',
    'The terminal comes first: which one, how it is named, what else vimado opens.',
    sec(C, 'TUI first'),
    '## Programs',
    *pick('Core', 'terminal', 'terminal_cwd', 'terminal_names', 'file_manager', 'screenshot_cmd', 'docs'),
    '## dmenu',
    *ALL('dmenu'),
)
page(
    'customize',
    'bar',
    'ba',
    'Bar',
    'The top bar\u2019s cells, their order, and polled cells of your own.',
    *pick('Core', 'wibar', 'tasklist', 'cells', 'fold'),
)
page(
    'customize',
    'gutter',
    'gu',
    'Gutter',
    'The side column that maps the document: one row per line, one cell per client.',
    *pick('Core', 'gutter', 'gutter_side', 'gutter_sections', 'minimap'),
)
page(
    'customize',
    'windows',
    'wi',
    'Windows',
    'Titlebars, docks, zen mode, and how floating and GUI clients are drawn.',
    *pick('Core', 'titlebar', 'client_actions', 'dock', 'zen'),
    *pick('Flavor toggles', 'titlebars_on_tiled', 'insets', 'layers'),
)
page(
    'customize',
    'lines',
    'li',
    'Lines and layouts',
    'Lines come and go by themselves. These keys shape them and the layouts on them.',
    KN['Lines'][0],
    *pick('Lines', 'max_lines', 'A new line', 'A line is', 'Lines fold', 'A restart', 'global_ink', 'Retired'),
    sec(C, 'Scroll layout'),
    sec(C, 'BSP'),
)
page(
    'customize',
    'rules',
    'ru',
    'Window rules',
    'Send a window to a line, or set its properties when it opens.',
    *pick('Lines', 'line_rules', 'client_rules', 'rules'),
)
page(
    'customize',
    'keys',
    'ke',
    'Keys and modes',
    'Move, drop or add keys, and make whole modes of your own.',
    *pick('Core', 'modkey'),
    KN['Keys'][0],
    *ALL('Keys'),
    *pick('Core', 'keyhint', 'palette'),
    '## Modal layer',
    KN['Modal layer'][0],
    *ALL('Modal layer'),
    sec(C, 'Migrating (ADR 0016)', level=2),
    sec(C, 'Migrating (ADR 0014)', level=2),
)
page(
    'customize',
    'launch',
    'la',
    'Launch and scratchpads',
    'One letter per default app, and windows you toggle.',
    sec(C, 'Launch substate'),
    sec(C, 'Scratchpads'),
)
page(
    'customize',
    'notifications',
    'nt',
    'Notifications',
    'Rules and templates for toasts.',
    body(C, 'Notifications'),
    '## Startup toasts',
    *pick('Flavor toggles', 'show_toast', 'warn_notify_owner'),
)
page(
    'customize',
    'power',
    'pw',
    'Power and session',
    'Lock, blank, suspend, battery, and what runs at login.',
    *pick('Core', 'power', 'battery', 'autostart', 'Lid', 'Keyboard layouts'),
)
page(
    'customize',
    'touch',
    'to',
    'On-screen keyboard',
    'vimado\u2019s own keyboard, or an external one.',
    body(C, 'On-screen keyboard'),
    *pick('Core', 'osk'),
)

page(
    'themes',
    'themes',
    'th',
    'The twelve themes',
    'Two skins, six themes each.',
    body('THEMES', 'Themes, density and screens'),
    body(C, 'Themes'),
    sec('THEMES', 'Themes', False),
    sec('THEMES', 'manga', level=3),
    sec('THEMES', 'nahui', level=3),
    sec('THEMES', 'The top bar per skin', level=2),
    sec(C, 'Colors'),
)
page(
    'themes',
    'tour',
    'to',
    'Tour',
    'The gutter, the launcher, menus, wallpapers and toasts, in both skins.',
    sec('THEMES', 'Tour'),
)
page(
    'themes',
    'windows',
    'wi',
    'Insets and layers',
    'How GUI, floating and sticky clients are set apart.',
    sec('THEMES', 'Insets', level=2),
    sec('THEMES', 'Layers', level=2),
)
page(
    'themes',
    'day-night',
    'dn',
    'Day and night',
    'Switch a pair of themes on a schedule or by the sun.',
    sec('THEMES', 'Day and night'),
)
page(
    'themes',
    'wallpaper',
    'wa',
    'Wallpaper',
    'Pattern, panel or full bleed.',
    KN['Wallpaper modes'][0],
    *ALL('Wallpaper modes'),
    *ALL('Wallpaper SFX'),
    *pick('Flavor toggles', 'show_registration'),
)
page(
    'themes',
    'apps',
    'ap',
    'Kitty, GTK and Qt',
    'Apps themed from the same tokens.',
    sec(C, 'Kitty'),
    sec(C, 'GTK'),
    sec(C, 'Qt'),
)
page(
    'themes',
    'density',
    'de',
    'Density and screens',
    'Touch, TV, high DPI and portrait screens.',
    body(C, 'Density'),
    sec('THEMES', 'Density'),
    sec('THEMES', 'DPI'),
    sec('THEMES', 'Portrait and short screens'),
)

page(
    'api',
    'rules',
    'ru',
    'Rules and versioning',
    'vimado.api, the one module promised stable.',
    body('API', 'vimado.api: the API for your own modules'),
    sec('API', 'Rules'),
    sec('API', 'Versioning'),
    sec('API', 'init'),
)
page('api', 'entries', 'en', 'Entries', 'Every function of vimado.api.', sec('API', 'Entries'))
page(
    'api',
    'signals',
    'si',
    'Signals and an example',
    'What api.on can listen to, and a whole module.',
    sec('API', 'Signals'),
    sec('API', 'A whole module'),
)

page(
    'ai',
    'chat',
    'ai',
    'vimado AI',
    'A local Ollama model that asks before it changes anything.',
    body('ai', 'vimado AI'),
    *ALL('vimado AI'),
    *[sec('ai', s[1]) for s in SEC['ai'] if s[0] == 2 and s[1] != 'Development'],
)
page(
    'ai',
    'mcp',
    'mc',
    'MCP setup',
    'Let an agent see and drive the session, in tiers.',
    body('mcp', 'MCP: let an agent see and drive your vimado session'),
    *ALL('MCP'),
    sec('mcp', 'Setup'),
    sec('mcp', 'What the agent may do'),
)
page(
    'ai',
    'tools',
    'to',
    'MCP tools',
    'Config, modes, logs, widgets, notifications and resources.',
    *[
        sec('mcp', t)
        for t in [
            'Live config',
            'Modal state',
            'Log, tokens, contrast',
            'Widgets, watchers, keys, rules',
            'Notifications, session',
            'Resources',
        ]
    ],
)
page(
    'ai',
    'threats',
    'tm',
    'Threat model',
    'What vimado defends against, and the tier for nested sessions.',
    sec('mcp', 'Threat model'),
    sec('mcp', 'Dev tier: nested sessions only'),
)

page(
    'keys',
    'tables',
    'k1',
    'Global and normal keys',
    'Every global key, and every key of normal mode.',
    ('keys', ['global', 'normal']),
    kind='ref',
    gen='Generated from the keytables in `vimado/modes/normal/` by `make gen-keys`. `make check-keys` fails when it drifts.',
)
page(
    'keys',
    'tables2',
    'k2',
    'Keys of the other modes',
    'The tag and launch leaders, visual, client, media and pointer mode.',
    ('keys', ['tag', 'launch', 'visual', 'client', 'media', 'pointer']),
    kind='ref',
    gen='Generated from the mode keytables by `make gen-keys`. `make check-keys` fails when it drifts.',
)
page(
    'customize',
    'knobs',
    'kn',
    'Config keys',
    'Every key config.lua can set, A to Z.',
    ('knobs',),
    kind='ref',
    gen='Generated as `docs/CONFIG.md` by `make gen-config`, from `vimado/knobs.lua` and `vimado/defaults.lua`.',
)
page(
    'themes',
    'ids',
    'id',
    'Theme ids',
    'The value `theme` takes, with its colours.',
    ('themes',),
    kind='ref',
    gen='Generated from the design system\u2019s `tokens.json`.',
)
page(
    'api',
    'reference',
    'fn',
    'Functions and signals',
    'Every entry of vimado.api and what each signal carries.',
    ('api',),
    kind='ref',
    gen='Generated from `vimado/api.lua`.',
)
page(
    'ai',
    'reference',
    'mt',
    'Tool list',
    'Every MCP tool, by tier, with its arguments.',
    ('tools',),
    kind='ref',
    gen='Generated in `docs/mcp.md` by `make gen-mcp`, from the tools\u2019 own schemas. `make check-mcp` fails when it drifts.',
)
page(
    'dev',
    'contributing',
    'co',
    'Contributing',
    'The way to a first change, what is welcome, and the tools.',
    body('CONTRIBUTING', 'Contributing to vimado'),
    sec('CONTRIBUTING', 'Your first change'),
    sec('CONTRIBUTING', 'What is welcome'),
    sec('CONTRIBUTING', 'Commits and pull requests'),
    sec('CONTRIBUTING', 'Tools'),
)
page(
    'dev',
    'verify',
    've',
    'Test a change',
    'The gate, nested sessions, captures, generated files and tutor lessons.',
    *[
        sec('CONTRIBUTING', t)
        for t in ('Verify', 'Nested sessions', 'Captures', 'Generated files', 'Tutor lessons')
    ],
)
page(
    'dev',
    'somewm',
    'sw',
    'Test on somewm',
    'What the test on the Wayland backend covers, and how to build somewm for it.',
    *whole('somewm-tests'),
)
page(
    'dev',
    'bench',
    'be',
    'Benchmarks',
    'Time window management in vimado and in stock awesome.',
    *whole('BENCHMARKS'),
)
page(
    'dev',
    'make',
    'mk',
    'Make targets',
    'Every make target, and the variables they take.',
    *whole('MAKE'),
)
page(
    'dev',
    'maintaining',
    'ma',
    'Maintaining',
    'How the packages and a release are made.',
    body('MAINTAINING', 'Maintaining vimado'),
    sec('MAINTAINING', 'Packages'),
    sec('MAINTAINING', 'Releases'),
)
page(
    'dev',
    'agents',
    'ag',
    'Work on MCP and vimado AI',
    'Tests for both, and how to add an MCP tool.',
    sec('mcp', 'Testing'),
    sec('ai', 'Development'),
)
page(
    'dev',
    'adr',
    'ad',
    'Decisions',
    'Why vimado is built the way it is: one record per decision, kept after it is replaced.',
    ('adrs',),
)
for a in reversed(ADR.values()):
    page('dev', 'adr-' + a['n'], str(int(a['n'])), a['title'], '', ('adr', a), kind='adr')
for p in pages:
    p['ref'] = (
        {
            'keys': [('keys-tables', 'Global and normal keys'), ('keys-tables2', 'Keys of the other modes')],
            'themes': [('themes-ids', 'Theme ids')],
            'api': [('api-reference', 'Functions and signals')],
        }.get(p['line'], [])
        if p['kind'] == 'guide'
        else []
    )
    if p['id'] in ('ai-mcp', 'ai-tools', 'ai-threats'):
        p['ref'] = [('ai-reference', 'Tool list')]
pages.sort(key=lambda p: ([l for l, _ in LINES].index(p['line']), p['kind'] == 'ref'))

for s, (pre, items) in KN.items():
    for i, b in enumerate(items):
        assert (s, i) in picked, ('unplaced', s, b[:60])

# ---- where does each doc heading live now
where = {}


def note(doc_line, pid):
    where.setdefault(doc_line, pid)


SRC = {}
for p in pages:
    for part in p['parts']:
        if isinstance(part, str):
            for m in re.finditer(r'^#{2,4} (.*)$', part, re.M):
                note(slug(m[1]), p['id'])
            for m in re.finditer(r'<a id="([\w-]+)"', part):
                note(m[1], p['id'])
        elif part[0] == 'knob':
            for m in re.finditer(r'<a id="([\w-]+)"', part[1]):
                note(m[1], p['id'])
first = {
    'README': 'start-vimado',
    'INSTALL': 'start-install',
    C: 'customize-config',
    'KEYBINDINGS': 'keys-global',
    'THEMES': 'themes-themes',
    'API': 'api-rules',
    'mcp': 'ai-mcp',
    'ai': 'ai-chat',
    'MIGRATING': 'start-migrating',
    'ASSETS': 'start-programs',
    'CONTRIBUTING': 'dev-contributing',
    'MAKE': 'dev-make',
    'BENCHMARKS': 'dev-bench',
    'somewm-tests': 'dev-somewm',
    'MAINTAINING': 'dev-maintaining',
    'CREDITS': 'start-vimado',
}
special = {
    'core': 'customize-config',
    'notifications': 'customize-notifications',
    'on-screen-keyboard': 'customize-touch',
    'flavor-toggles': 'customize-windows',
    'themes-1': 'themes-themes',
}
DOCWHERE = {
    (C, k): v
    for k, v in {
        'keys': 'customize-keys',
        'modal-layer': 'customize-keys/modal-layer',
        'mcp': 'ai-mcp',
        'vimado-ai': 'ai-chat',
        'dmenu': 'customize-terminal/dmenu',
        'core': 'customize-config',
        'lines': 'customize-lines',
        'wallpaper-modes': 'themes-wallpaper',
        'wallpaper-sfx': 'themes-wallpaper/wallpaper_sfx',
        'flavor-toggles': 'customize-windows',
    }.items()
}
for p in pages:
    for x in p['parts']:
        d, hs, t = (
            (x.doc, x.heads, x)
            if isinstance(x, Part)
            else (C, [], x[1])
            if not isinstance(x, str) and x[0] == 'knob'
            else (None, [], '')
        )
        for h, own in hs + [(m, True) for m in re.findall(r'<a id="([\w-]+)"', t)]:
            DOCWHERE.setdefault((d, h), p['id'] + ('/' + h if own else ''))
for l, t, _ in SEC['mcp']:  # the tool list is a reference page of its own
    if l == 3 and re.search(rf'^### {re.escape(t)}\n\nTier `', src['mcp'], re.M):
        used.add(('mcp', t))
        DOCWHERE['mcp', slug(t)] = f'ai-reference/{t}'
DOCWHERE['mcp', 'tools'] = 'ai-reference'
used.add(('mcp', 'Tools'))
SKIP = {
    ('README', 'Screenshots'),  # the same captures as THEMES.md's tour
    ('README', 'Documentation'),  # an index of files: here the gutter is the index
    ('MAINTAINING', 'Design snapshots'),  # needs a private branch
    ('MAINTAINING', 'Woodpecker'),  # needs a private forge
}
# docs/*.md that the site doesn't cut into pages; links to them go to the repository
SKIPDOC = {
    'CONFIG',  # placed whole: the Config keys page
    'awesome-git',  # for people who test vimado on an unreleased awesome
}
left = [(k, t) for k in SEC for l, t, _ in SEC[k] if l and (k, t) not in used | SKIP]
left += sorted(f.name for f in (R / 'docs').glob('*.md') if f.stem not in DOCS.keys() | SKIPDOC)
if left:
    sys.exit(f'docs on no page: {left}\nGive each a page in site/build.py, or name it in SKIP or SKIPDOC.')
if gone := {(k, t) for k, t in SKIP if t not in {s[1] for s in SEC[k]}}:
    sys.exit(f'SKIP names sections that are gone: {gone}')
CUR = None
BLOB = REPO + '/blob/main/'
# Issues in the private tracker and design artifacts: readers can't open either.
PRIVATE = re.compile(r'https://(?!github\.com/)[^/]+/(?:[^/]+/[^/]+/(?:issues|pulls)/\d+|artifact/)')
GP = {
    **{g: 'keys-tables' for g in ('global', 'normal')},
    **{g: 'keys-tables2' for g in ('tag', 'launch', 'visual', 'client', 'media', 'pointer')},
}


def link(u):
    if u.startswith('REF#'):
        return f'#{GP[u[4:]]}/{u[4:]}'
    m = re.search(r'(?:^|/docs/adr/)(00\d\d)-[\w-]+\.md$', u)
    if m:
        return '#dev-adr-' + m[1]
    if PRIVATE.match(u):
        return None
    if u.startswith('http'):
        return u
    f, _, a = u.partition('#')
    doc = Path(f).stem if f.endswith('.md') else None
    if doc == 'CONFIG':
        return '#customize-knobs' + ('/' + a if a else '')
    if f and doc not in first:
        at = (R / DOCS[CUR]).parent / f
        if not at.exists():
            missing.append(u)
            return BLOB + f
        return f'{REPO}/{"tree" if at.is_dir() else "blob"}/main/{at.resolve().relative_to(R)}'
    if (doc or CUR, a) in DOCWHERE:
        return '#' + DOCWHERE[doc or CUR, a]
    if a in where:
        return f'#{where[a]}/{a}'
    if a in special:
        return '#' + special[a]
    if a:
        missing.append(u)
    return '#' + (first[doc] if doc else 'home')


missing = []
TWINS = set()
shots = {}  # the capture's name in out/shots/ -> its file


def shot(f):
    """Registers a capture; returns its URL and its size as attributes."""
    shots[f.stem] = f
    w, h = Image.open(f).size
    k = min(1, 960 / max(w, h))
    return f'shots/{f.stem}.webp', f'width="{round(w * k)}" height="{round(h * k)}"'


def twins(f):
    """The nahui captures of what a manga capture shows, as data attributes; site.js swaps them in."""
    s = f.stem
    if s.startswith('theme-') or 'nahui' in s:
        return ''
    found = {}
    if s == 'screenshot':
        found = {t: f.parent / f'screens/theme-nahui-{t}.png' for t in ('midnight', 'paper')}
    for t in ('midnight', 'paper'):
        for n in (s.replace('manga-kami', f'nahui-{t}'), f'{s}-nahui-{t}', f'{s}-nahui' if t == 'midnight' else s):
            q = f.with_name(n + '.png')
            if n != s and q.exists():
                found[t] = q
                break
    TWINS.update(q.stem for q in found.values())
    return ''.join(f' data-{t}="{shot(q)[0]}"' for t, q in found.items())


def image(alt, u):
    f = R / 'docs' / u.removeprefix('docs/')
    if f.suffix == '.gif':
        return recording(f, alt)
    src_, size = shot(f)
    skin = ' class="nahui"' if 'nahui' in f.stem else ''
    return f'<img src="{src_}"{skin} alt="{html_attr(alt)}" loading="lazy" {size}{twins(f)}>'


def recording(f, alt):
    """A still of the first frame; site.js loads the moving copy later, unless the reader asked for less motion."""
    w, h = Image.open(f).size
    return (
        f'<span class="rec"><img src="shots/{f.stem}.webp" data-play="shots/{f.stem}-play.webp" alt="{html_attr(alt)}" width="{w}" height="{h}">'
        '<button type="button" class="play">Play the recording</button></span>'
    )


html_attr = lambda s: s.replace('&', '&amp;').replace('"', '&quot;') if '&' not in s else s.replace('"', '&quot;')
M = MD(link, image)

HEAD = {
    'terminal': 'Pick the terminal, editor and launcher',
    'terminal_cwd': 'Open terminals where you are',
    'terminal_names': 'Name terminals by their program',
    'file_manager': 'Pick the file manager',
    'screenshot_cmd': 'Replace the screenshot command',
    'docs': 'Read these docs from vimado',
    'dmenu': 'Use the palette as dmenu',
    'wibar': 'Order the bar\u2019s cells',
    'tasklist': 'Shorten window names in the bar',
    'cells': 'Poll a cell of your own',
    'fold': 'Fold the monitoring widgets',
    'gutter': 'Show or hide the gutter',
    'gutter_side': 'Move the gutter to the other edge',
    'gutter_sections': 'Choose what the gutter holds',
    'minimap': 'Label the minimap\u2019s cells',
    'titlebar': 'Choose the titlebar\u2019s glyphs',
    'client_actions': 'Choose the middle-click actions',
    'dock': 'Dock a window to a screen edge',
    'zen': 'Hide everything with zen mode',
    'titlebars_on_tiled': 'Titlebars or bar tabs',
    'insets': 'Set GUI windows off as insets',
    'layers': 'Lift floating windows',
    'max_lines': 'Limit the number of lines',
    'global_ink': 'Pick the default ink',
    'line_rules': 'Send a window to a line',
    'client_rules': 'Set a window\u2019s properties',
    'rules': 'Use raw awesome rules',
    'modkey': 'Change mod',
    'keys': 'Move, drop or add a global key',
    'mode_keys': 'Add keys to a mode',
    'modes': 'Make a mode of your own',
    'keyhint': 'Show key hints',
    'palette': 'Set up the command palette',
    'modal': 'Turn the modal layer on or off',
    'show_toast': 'Silence the startup toast',
    'warn_notify_owner': 'Run another notification daemon',
    'power': 'Lock, blank and suspend',
    'battery': 'Set the battery warnings',
    'autostart': 'Run commands at login',
    'osk.cmd': 'Use an external keyboard',
    'reload_on_save': 'Restart when you save',
    'init': 'Run your own startup code',
    'wallpaper_mode': 'Pick a wallpaper mode',
    'wallpaper_images': 'Use your own images',
    'wallpaper_ink_print': 'Print images in ink',
    'wallpaper_sfx': 'Change the big word',
    'show_registration': 'Add print-page marks',
    'ai': 'Turn vimado AI on',
    'mcp': 'Turn MCP on',
}
KNOWN = set(re.findall(r'^### (\w+)$', (R / 'docs/CONFIG.md').read_text(), re.M))
HOME = {}


def knob(b, pid):
    b = re.sub(r'^\*\*(.*?)\*\*', r'\1', b)
    anchor = ''
    m = re.match(r'^<a id="([\w-]+)"></a>', b)
    if m:
        anchor = f'<span id="{m[1]}"></span>'
        b = b[m.end() :]
    b = re.sub(
        r'^(?:\[`[^`]+`\]\(CONFIG\.md#\w+\)(?:, | and )?)+', lambda m: re.sub(r'\[(`[^`]+`)\]\([^)]*\)', r'\1', m[0]), b
    )
    m = re.match(r'^((?:`[^`]+`(?: \((?:default|unset)[^)]*\))?(?:, | and )?)+)', b)
    if not m or not b.startswith('`'):  # prose bullet: plain paragraph(s)
        return M.blocks(b.split('\n')), None
    head = m[1]
    rest = b[m.end() :]
    # "(default `x`)" right after the name(s)
    defaults = re.findall(r'`([^`]+)`(?: \((?:default )?([^)]*)\))?', head)
    names = [d[0] for d in defaults]
    val = ''
    if len(names) == 1:
        val = defaults[0][1]
        m2 = re.match(r'^ \(((?:default|unset)(?:[^()]|\([^()]*\))*)\)', rest)
        if m2 and not val:
            val = m2[1]
            rest = rest[m2.end() :]
        m2 = re.match(r'^\s*(?:—|:)\s*(?:default\s+)?(`\{.*?\}`|`"[^`]*"`)', rest, re.S) if not val else None
        if m2:
            val = m2[1]
            rest = rest[m2.end() :]
        m2 = re.match(r'^ = (.*)$', '')
        if ' = ' in names[0]:
            names[0], val = names[0].split(' = ', 1)
    val = re.sub(r'\s+', ' ', re.sub(r'^default\s*', '', val)).strip()
    if len(names) > 1:
        rest = head + rest
    rest = re.sub(r'^[\s:—;,.]+', '', rest)
    m = re.match(r'^(\((?:#\d+|ADR \d+|, )+\))\s*(?::|—)\s*', rest)  # leading refs go to the end of the first paragraph
    if m:
        f, sep, tail = rest[m.end() :].partition('\n\n')
        rest = f'{f.rstrip()} {m[1]}{sep}{tail}'
    if rest and rest[0].islower():
        rest = rest[0].upper() + rest[1:]
    # break walls: a sentence that opens on a sub-key starts a paragraph
    top0 = names[0].split('.')[0]
    rest = re.sub(r'(?<=[.)])\s+(?=`(?:%s\.)?[\w.]+`(?: \(|:| — | may also|\s*=))' % re.escape(top0), '\n\n', rest)
    rest = re.sub(r'\n(?=```)', '\n\n', rest)
    kid = slug(names[0]).replace('.', '-')
    top = [n.split('.')[0] for n in names]
    for t in top:
        if t in KNOWN:
            HOME.setdefault(t, (pid, kid, HEAD.get(names[0], names[0])))
        else:
            print('knob without data:', t)
    refs = ' '.join(f'<a href="#customize-knobs/{t}"><code>{esc(n)}</code></a>' for n, t in zip(names, top))
    if names[0] not in HEAD:
        print('no heading for', names[0])
    if f'id="{kid}"' in anchor:
        anchor = ''
    return (
        f'{anchor}<h3 id="{kid}">{esc(HEAD.get(names[0], names[0]))}</h3><p class="keyref">Key: {refs}</p>{M.blocks(rest.split(chr(10)))}',
        kid,
    )


KNOBPAGE = {
    'launch': ('customize-launch', 'launch-substate', 'Launch substate'),
    'scratch': ('customize-launch', 'scratchpads', 'Scratchpads'),
    'notifications': ('customize-notifications', '', 'Notifications'),
    'density': ('themes-density', 'density', 'Density'),
    'theme': ('themes-themes', 'themes', 'Themes'),
    'kitty': ('themes-apps', 'kitty', 'Kitty'),
    'gtk': ('themes-apps', 'gtk', 'GTK'),
    'qt': ('themes-apps', 'qt', 'Qt'),
    'scroll': ('customize-lines', 'scroll-layout', 'Scroll layout'),
    'osk': ('customize-touch', '', 'On-screen keyboard'),
}
clean = lambda r: M.inline(re.sub(r'^(a|an) ', '', re.sub(r', got \?$', '', r)).replace('one of: ', '')) if r else ''


def facts(rows):
    return '<dl class="facts">' + ''.join(f'<div><dt>{k}</dt><dd>{v}</dd></div>' for k, v in rows) + '</dl>'


def desc(c):
    return (
        f'<p>{M.inline(re.sub(chr(10), " ", c))}</p>'
        if c
        else '<p class="gap">The source has no description for this one yet.</p>'
    )


def table(head, rows):
    return '<div class="tw"><table class="c%d fields"><thead><tr>%s</tr></thead><tbody>%s</tbody></table></div>' % (
        len(head),
        ''.join(f'<th scope="col">{h}</th>' for h in head),
        ''.join('<tr>' + ''.join(f'<td>{c}</td>' for c in r) + '</tr>' for r in rows),
    )


def breakable(h):
    """Field names may wrap after a dot or an underscore, not inside a word."""
    return re.sub(r'<tr><td><code>[^<]+', lambda m: re.sub(r'([._])', r'\1<wbr>', m[0]), h)


def r_knobs():
    """docs/CONFIG.md as it is: one section per ### entry, its bullets as facts, its table as fields."""
    t = (R / 'docs/CONFIG.md').read_text().replace('](#', '](CONFIG.md#')
    intro = t[t.index('\n', 2) : t.index('The entries are generated')]
    body_ = re.search(r'gen:config:knobs:start -->(.*?)<!-- gen:config:knobs:end', t, re.S)[1]
    out = [M.blocks(intro.split('\n')) + '<span id="every-key"></span>']
    for e in re.split(r'^### ', body_, flags=re.M)[1:]:
        n, _, rest = e.partition('\n')
        L = rest.strip().split('\n')
        k = next(i for i, l in enumerate(L) if re.match(r'- [A-Z]\w*: ', l))
        f = dict(re.match(r'- (\w+): (.*)', l).groups() for l in L[k:] if re.match(r'- \w+: ', l))
        tail = [l.removeprefix('- ') for l in L[k:] if not re.match(r'- \w+: ', l)]  # keeps "- Keys of …: …" as a line
        guide = f.pop('Guide')
        rows = [(a.lower(), M.inline(b)) for a, b in f.items()]
        out.append(
            f'<section class="ent"><h2 id="{n}"><code>{n}</code></h2>'
            + facts(rows).replace('"facts"', f'"facts n{len(rows)}"')
            + M.blocks(L[:k])
            + (breakable(M.blocks(tail).replace('<table class="c4"', '<table class="c4 fields"')) if any(tail) else '')
            + f'<p class="toguide">Guide: {M.inline(guide).replace("<code>", "").replace("</code>", "")}</p></section>'
        )
        INDEX.append(
            (
                n,
                re.sub('`', '', f['Type'])
                + (': ' + f['Values'].replace('`', '') if 'Values' in f and len(f['Values']) < 40 else ''),
            )
        )
    ret = t[t.index('## Retired and renamed') :]
    return (
        ''.join(out)
        + '<section class="ent">'
        + M.blocks([l for l in ret.split('\n') if not l.startswith('<!--')])
        + '</section>'
    )


TITLES = dict(
    zip(
        'global normal tag launch visual client media pointer'.split(),
        [
            'Global keys',
            'Normal mode',
            'Tag leader',
            'Launch substate',
            'Visual mode',
            'Client mode',
            'Media mode',
            'Pointer mode',
        ],
    )
)
GUIDEOF = dict(
    zip(
        TITLES,
        [
            'keys-global/global-keys',
            'keys-normal/normal-mode',
            'keys-leaders/tag-leader',
            'keys-leaders/launch-substate',
            'keys-modes/visual-mode',
            'keys-modes/client-mode',
            'keys-modes/media-mode',
            'keys-modes/pointer-mode',
        ],
    )
)


def r_keys(bs):
    return ''.join(
        f'<section class="ent"><h2 id="{b}">{TITLES[b]}</h2><p class="toguide">Guide: <a href="#{GUIDEOF[b]}">{TITLES[b].lower()}</a></p>{M.blocks(GEN[b].split(chr(10)))}</section>'
        for b in bs
    )


# manga first: it is the default skin
THEMES = sorted(TOKENS['color']['themes'], key=lambda t: not t['id'].startswith('manga'))
NOTE = {
    m[1]: esc(m[2]).replace(' (default)', ', the default')
    for m in re.finditer(r'^\| `([\w-]+)` (.*?) \| !\[', src['THEMES'], re.M)
}


def r_themes():
    out = []
    for t in THEMES:
        sw = ''.join(
            f'<i style="background:var(--{c})" title="{c}"></i>'
            for c in ['bg', 'surface-1', 'fg-1', 'accent']
            + ['ansi-' + a for a in 'red green yellow blue magenta cyan'.split()]
        )
        out.append(
            f'<section class="ent theme"><h2 id="{t["id"]}"><code>{t["id"]}</code></h2><div class="sw" data-theme="{t["id"]}">{sw}</div>'
            + facts([('name', esc(t['name'])), ('skin', t['id'].split('-')[0]), ('look', NOTE[t['id']])])
            + f'<p><button type="button" class="btn" data-set-theme="{t["id"]}">Show this site in {t["id"]}</button></p></section>'
        )
    return '<p class="toguide">Guide: <a href="#themes-themes">The twelve themes</a></p>' + ''.join(out)


def r_api():
    t = (R / 'vimado/api.lua').read_text()
    out = [
        f'<p class="toguide">Guide: <a href="#api-entries">Examples for every function</a></p><h2 id="functions">Functions</h2>'
    ]
    for m in re.finditer(
        r'((?:^-- .*\n)+)function M\.((?:ink|client|line)\.\w+|on|toast|pick|spawn)\((.*?)\)', t, re.M
    ):
        c = re.sub(r'^-- ?', '', m[1], flags=re.M).strip()
        out.append(
            f'<section class="ent"><h3 id="fn-{m[2].replace(".", "-")}"><code>api.{m[2]}({m[3]})</code></h3>{desc(c)}</section>'
        )
    out.append(
        '<h2 id="signals">Signals</h2><p class="toguide">Guide: <a href="#api-signals">Signals and an example</a></p>'
        + M.blocks(
            re.search(r'gen:api:signals:start -->(.*?)<!-- gen:api:signals:end', src['API'], re.S)[1].split('\n')
        ).replace('<table class="c3"', '<table class="c3 fields"')
    )
    return ''.join(out)


def r_tools():
    """docs/mcp.md's generated tool list as it is, cut into its tiers."""
    global CUR
    CUR = 'mcp'
    t = src['mcp']
    body_ = re.search(r'gen:mcp:tools:start -->(.*?)<!-- gen:mcp:tools:end', t, re.S)[1]
    out = ['<p class="toguide">Guide: <a href="#ai-mcp">MCP setup</a></p>']
    tier = None
    for e in re.split(r'^### ', body_, flags=re.M)[1:]:
        name, _, rest = e.partition('\n')
        t, on, text = re.match(r'\s*Tier `(\w+)`: (.*?)\n\n(.*)', rest, re.S).groups()
        if t != tier:
            tier = t
            out.append(f'<h2 id="tier-{t}">{t}</h2><p>{M.inline(on[0].upper() + on[1:])}</p>')
        out.append(
            f'<section class="ent"><h3 id="{name}"><code>{name}</code></h3>'
            + M.blocks(text.replace('No arguments.', '').split('\n')).replace(
                '<table class="c4"', '<table class="c4 fields args"'
            )
            + '</section>'
        )
    return ''.join(out)


SHORT = lambda k: f'<a href="#dev-adr-{k}">{k}</a>'


def chip(a):
    return f'<span class="st {a["label"].lower()}">{a["label"].lower()}</span>'


def r_adrs():
    out = []
    for lab, head, say in [
        x
        for x in (
            (
                'Accepted',
                'In force',
                'Newest first. A later record may still have changed part of an older one; the row says so.',
            ),
            ('Proposed', 'Proposed', ''),
            ('Superseded', 'Superseded', 'Kept for the history. Read the replacement instead.'),
        )
        if any(a['label'] == x[0] for a in ADR.values())
    ]:
        L = sorted((a for a in ADR.values() if a['label'] == lab), key=lambda a: a['n'], reverse=True)
        rows = []
        for a in L:
            by = '; '.join(f'{SHORT(k)} {v}' for k, v in a['by'] if lab != 'Superseded' and v != 'extends it')
            sup = a['sup']
            note = (
                f'<small>Read {SHORT(sup)}, {esc(ADR[sup]["title"])}</small>'
                if sup
                else f'<small>{by}</small>'
                if by
                else ''
            )
            rows.append(
                (
                    f'<b>{a["n"]}</b>',
                    f'<a href="#dev-adr-{a["n"]}">{M.inline(a["title"])}</a>{note}',
                    chip(a),
                    a['date'],
                )
            )
        out.append(
            f'<h2 id="{lab.lower()}">{head} <span class="n">{len(L)}</span></h2>'
            + (f'<p>{say}</p>' if say else '')
            + table(['no.', 'decision', 'status', 'date'], rows).replace('class="c4', 'class="adrs c4')
        )
    return ''.join(out)


def r_adr(a):
    sup = a['sup']
    h = ''
    if sup:
        h += f'<div class="gone"><b>This decision no longer holds.</b><p>It was replaced by <a href="#dev-adr-{sup}">{sup}, {esc(ADR[sup]["title"])}</a>. The text below is kept for the history.</p></div>'
    changed = [(k, v) for k, v in a['by'] if v in ('amends it',)]
    if changed:
        h += (
            '<div class="gone part"><b>Later decisions changed parts of this one.</b><ul>'
            + ''.join(f'<li><a href="#dev-adr-{k}">{k}, {esc(ADR[k]["title"])}</a> {v}</li>' for k, v in changed)
            + '</ul></div>'
        )
    fwd = {}
    for v, k in a['rel']:
        fwd.setdefault({'supersedes': 'replaces'}.get(v, v), []).append(SHORT(k))
    ext = [SHORT(k) for k, v in a['by'] if v == 'extends it']
    h += facts(
        [('status', chip(a)), ('date', a['date'])]
        + [(v, ', '.join(ks)) for v, ks in fwd.items()]
        + ([('extended by', ', '.join(ext))] if ext else [])
    ).replace('class="facts"', 'class="facts adrf"')
    h += f'<div class="asis"><b>Status, as written</b>{M.blocks(a["status"].split(chr(10)))}</div>'
    return h + M.blocks(a['body'].split('\n'))


for p in sorted(pages, key=lambda p: p['kind'] == 'ref'):
    h = []
    for part in p['parts']:
        CUR = getattr(part, 'doc', C)
        if isinstance(part, str):
            h.append(M.blocks(part.split('\n')))
        elif part[0] == 'unreleased':
            if not RELEASED:
                h.append(
                    '<div class="gone part"><b>vimado is not released yet.</b><p>There is no package to download: the AUR package and the '
                    '<code>.deb</code> below come with the first release. Until then, install from a checkout, with '
                    '<a href="#start-install/installsh">install.sh</a> or <a href="#start-install/system-wide">make install</a>.</p></div>'
                )
        elif part[0] == 'command':
            h.append(
                '<h2 id="command">The vimado command</h2><p>After <code>make install</code> it is <code>vimado</code>. In a checkout it is <code>bin/vimado</code>.</p>'
                + M.blocks(
                    [
                        '```',
                        *re.findall(r'^# (?:Usage: |       )(vimado .*)', (R / 'bin/vimado').read_text(), re.M),
                        '```',
                    ]
                )
            )
        elif part[0] == 'knob':
            h.append(knob(part[1], p['id'])[0])
        else:
            h.append(
                {
                    'knobs': r_knobs,
                    'keys': lambda: r_keys(part[1]),
                    'themes': r_themes,
                    'api': r_api,
                    'tools': r_tools,
                    'adrs': r_adrs,
                    'adr': lambda: r_adr(part[1]),
                }[part[0]]()
            )
    if p['id'] == 'customize-notifications':
        p['keys'].insert(0, 'notifications')
    if p['id'] == 'customize-touch':
        p['keys'] = ['osk']
    if p['id'] == 'customize-launch':
        p['keys'] = ['launch', 'scratch']
    if p['id'] == 'customize-lines':
        p['keys'] = ['scroll']
    if p['id'] == 'themes-themes':
        p['ref'] = [('themes-ids', 'Theme ids')]
        p['keys'] = ['theme']
    if p['id'] == 'themes-apps':
        p['keys'] = ['kitty', 'gtk', 'qt']
    if p['id'] == 'themes-density':
        p['keys'] = ['density']
    p['html'] = re.sub(
        r'^\s*<h2 id="([^"]+)">(.*?)</h2>',
        lambda m: f'<span id="{m[1]}"></span>' if re.sub('<[^>]+>', '', m[2]) == p['title'] else m[0],
        '\n'.join(h),
    )
    p['gen'] = M.inline(p['gen'])
    p['lead'] = M.inline(p['lead'])
    a = next((x[1] for x in p['parts'] if not isinstance(x, str) and x[0] == 'adr'), None)
    p['adr'] = a and dict(n=a['n'], status=a['label'].lower(), sup=a['sup'])
    ids = set()

    def uniq(m):
        i = m[1]
        k = i
        n = 1
        while k in ids:
            n += 1
            k = f'{i}-{n}'
        ids.add(k)
        return f' id="{k}"'

    p['html'] = re.sub(r' id="([^"]+)"', uniq, p['html'])
print(len(pages), 'pages', {l: sum(p['line'] == l for p in pages) for l, _ in LINES}, 'knobs', len(INDEX))

# ---- check internal links
ids = {p['id']: set(re.findall(r' id="([^"]+)"', p['html'])) for p in pages}


def dead(a):
    pid, _, h = a.partition('/')
    return a not in ('home', 'main') and (pid not in ids or bool(h) and h not in ids[pid])


bad = [
    (p['id'], a)
    for p in pages
    for a in re.findall(r'href="#([^"]+)"', p['html'])
    if dead(a)
]
# the links written by hand; the script's `${...}` ones come from the page list
bad += [(f, a) for f in PAGE for a in re.findall(r'href="#([\w/-]+)"', (SRCDIR / f).read_text()) if dead(a)]
# a page that already shows both skins side by side keeps them so
for p in pages:
    p['html'] = re.sub(
        r'<img [^>]*data-midnight="([^"]+)"[^>]*>',
        lambda m: re.sub(r' data-(?:midnight|paper)="[^"]+"', '', m[0]) if f'src="{m[1]}"' in p['html'] else m[0],
        p['html'],
    )
hero = image('A vimado desktop in manga-kami: three lines in the gutter, an editor, a file manager and a prompt, and the cat on the wallpaper', 'docs/screenshot.png')
demo = next(m for m in re.finditer(r'!\[([^\]]*)\]\((docs/demo\.gif)\)', src['README']))
data_home = dict(released=RELEASED, demo=recording(R / demo[2], demo[1]), shot=hero)
shown = ''.join(p['html'] for p in pages) + hero
shots = {n: f for n, f in shots.items() if n not in TWINS or f'shots/{n}.webp' in shown}
lost = sorted(n for n in shots if not any(f'shots/{n}.webp' in p['html'] + hero for p in pages))
if lost:
    sys.exit(f'captures the docs show but no page does: {lost}')
if bad or missing:
    sys.exit(f'broken internal links: {bad[:10]}; links without a target: {sorted(set(missing))}')
data = dict(
    home=data_home,
    themes=[dict(id=t['id'], sign=(re.findall(r'[^\x00-\xff]', t['name']) or [''])[0]) for t in THEMES],
    knobs=dict(INDEX),
    lines=[dict(id=i, name=n) for i, n in LINES],
    pages=[
        {k: p[k] for k in ('id', 'line', 'label', 'title', 'lead', 'html', 'kind', 'gen', 'ref', 'keys', 'adr')}
        for p in pages
    ],
)
(OUT / 'pages.js').write_text(
    'window.VIMADO_DOCS = '
    + json.dumps({'repo': REPO, **data}, ensure_ascii=False)
    .replace('&lt;this-repo&gt;', REPO + '.git')
    .replace('</script', '<\\/script')
    + ';\n'
)

# ---- themes from tokens.json
tok = TOKENS
css_src = (SRCDIR / 'site.css').read_text()
val = lambda v: re.sub(r'\{([\w-]+)\}', r'var(--\1)', v)
themes = [t['id'] for t in tok['color']['themes']]
allv = {t['name']: t for t in tok['color']['tokens']}
need = set(re.findall(r'var\(--([\w-]+)', css_src + (SRCDIR / 'index.html').read_text())) & set(allv)
while True:
    more = {
        a
        for n in need
        for v in ([allv[n]['value']] if isinstance(allv[n]['value'], str) else allv[n]['value'].values())
        for a in re.findall(r'\{([\w-]+)\}', v)
    } & set(allv)
    if more <= need:
        break
    need |= more


def tv(n, th):
    v = allv[n]['value']
    return val(v if isinstance(v, str) else v[th])


tcss = ''.join(
    f'[data-theme="{th}"] {{ color-scheme: {"dark" if contrast.lum(contrast.resolve(TOKENS, th, "bg")) < 0.18 else "light"}; '
    + ' '.join(f'--{n}: {tv(n, th)};' for n in sorted(need))
    + ''.join(f' --{v}: #{c[0]:02x}{c[1]:02x}{c[2]:02x};' for v, c in contrast.fixes(TOKENS, th).items())
    + ' }\n'
    for th in themes
)
if low := contrast.failures(TOKENS, themes):
    sys.exit('colours that do not read (site/contrast.py):\n' + '\n'.join(low))

# ---- fonts, subset to what the pages use
chars = set(
    json.dumps(data, ensure_ascii=False)
    + ''.join((SRCDIR / f).read_text() for f in PAGE)
) | {chr(c) for c in range(32, 127)}


def face(fam, f, w, cs):
    out = OUT / 'f.woff2'
    u = ','.join(f'U+{ord(c):04X}' for c in sorted(cs) if ord(c) > 31)
    subprocess.run(
        [
            sys.executable,
            '-m',
            'fontTools.subset',
            str(f if isinstance(f, Path) else R / 'fonts' / f),
            f'--unicodes={u}',
            '--flavor=woff2',
            '--layout-features=kern,liga,calt',
            '--name-IDs=0,1,2,3,4,5,6,13,14',  # 13 and 14: the licence, which the OFL wants in every copy
            f'--output-file={out}',
        ],
        check=True,
    )
    b = out.read_bytes()
    out.unlink()
    print(Path(f).name, len(b) // 1024, 'KB')
    return f'@font-face {{ font-family: "{fam}"; font-weight: {w}; font-display: swap; src: url(data:font/woff2;base64,{base64.b64encode(b).decode()}) format("woff2"); }}\n'


A = {c for c in chars if ord(c) < 128}
K = {c for c in chars if ord(c) > 0x3000}
fcss = ''.join(
    [
        face('Iosevka Charon', H / 'fonts/IosevkaCharon-Regular.ttf', 400, chars),
        face('Iosevka Charon', 'IosevkaCharon-Bold.ttf', 700, chars),
        face('Iosevka Charon Mono', 'IosevkaCharonMono-Regular.ttf', 400, chars),
        face('Iosevka Charon Mono', 'IosevkaCharonMono-Bold.ttf', 700, chars),
        face('Darumadrop One', 'darumadrop-one-v14-latin-regular.ttf', 400, chars),
        face('Permanent Marker', 'PermanentMarker-Regular.ttf', 400, A),
        face('Yusei Magic', 'yusei-magic-v16-japanese_latin-regular.ttf', 400, K),
        face('Inter', 'Inter-Regular.ttf', 400, chars),
        # fonts/ has no bold Inter: its narrow sister beats a faux bold
        face('Inter', 'InterTight-SemiBold.ttf', 700, chars),
        face('Inter Tight', 'InterTight-SemiBold.ttf', 700, chars),
        face('JetBrains Mono', 'JetBrainsMono-Regular.ttf', 400, chars),
        face('JetBrains Mono', 'JetBrainsMono-Bold.ttf', 700, chars),
    ]
)
(OUT / 'fonts.css').write_text(fcss)
(OUT / 'themes.css').write_text('/* Generated from tokens.json of the design system. */\n' + tcss)
for f in SRCDIR.iterdir():
    shutil.copyfile(f, OUT / f.name)
# without JavaScript the page is this list, and what a search engine without it reads
index = ''.join(
    f'<li><a href="{BLOB}{f}">{esc(next(s[1] for s in SEC[k] if s[0] == 1).replace('`', ''))}</a></li>' for k, f in DOCS.items()
)
t = (OUT / 'index.html').read_text()
assert '<!-- docs -->' in t
(OUT / 'index.html').write_text(t.replace('<!-- docs -->', f'<ul>{index}</ul>'))
(OUT / 'shots').mkdir(exist_ok=True)
for n, f in sorted(shots.items()):
    im = Image.open(f).convert('RGB')
    im.thumbnail((960, 960))
    im.save(OUT / 'shots' / f'{n}.webp', quality=72)
g = R / demo[2]
frames, times = [], []
for x in ImageSequence.Iterator(Image.open(g)):
    frames.append(x.convert('RGB'))
    times.append(x.info['duration'])
frames[0].save(OUT / 'shots' / f'{g.stem}.webp', quality=72)
# flat ink and text: lossless is smaller here than a good lossy one, and under half the GIF
frames[0].save(
    OUT / 'shots' / f'{g.stem}-play.webp', save_all=True, append_images=frames[1:], duration=times, lossless=True, method=3
)
print(
    'shots',
    len(shots),
    sum(f.stat().st_size for f in (OUT / 'shots').iterdir()) // 1024,
    'KB; pages.js',
    (OUT / 'pages.js').stat().st_size // 1024,
    'KB',
)

# ---- check the output as a host serves it
SITE = 'https://vimado.org/'
LIMIT = {'pages.js': 1000, 'fonts.css': 350, 'social.png': 300}  # KB, uncompressed
LIMIT_SHOT, LIMIT_ALL = 1500, 8000
wrong = []
refs = [('pages.js', u) for p in pages for u in re.findall(r' (?:src|data-\w+)="(shots/[^"]+)"', p['html'])]
for f in ('index.html', '404.html'):
    t = (OUT / f).read_text()
    refs += [(f, u) for u in re.findall(r'<(?:link|script|img)\b[^>]* (?:href|src)="([^"]+)"', t)]
    refs += [(f, u) for u in re.findall(r'<meta property="og:image" content="([^"]+)"', t)]
for f in ('fonts.css', 'themes.css', 'site.css'):
    refs += [(f, u) for u in re.findall(r'url\(["\']?([^"\')]+)', (OUT / f).read_text())]
for f, u in refs:
    # the site's own address is only for tags that need a full one; anything else loads from another host
    if not u.startswith('data:') and not (OUT / (u.removeprefix(SITE).lstrip('/') or 'index.html')).is_file():
        wrong.append(f'{f} loads {u}: not in the output')
size = {str(f.relative_to(OUT)): f.stat().st_size // 1024 for f in OUT.rglob('*') if f.is_file()}
wrong += [
    f'{f}: {n} KB, the limit is {m}'
    for f, n in size.items()
    if n > (m := LIMIT_SHOT if f.startswith('shots/') else LIMIT.get(f, 100))
]
if sum(size.values()) > LIMIT_ALL:
    wrong.append(f'the site: {sum(size.values())} KB, the limit is {LIMIT_ALL}')
if wrong:
    sys.exit('the output is wrong:\n' + '\n'.join(wrong))
print(len(size), 'files', sum(size.values()), 'KB, checked')
