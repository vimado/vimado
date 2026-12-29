"""WCAG contrast of the site's colour pairs in every theme, over tokens.json."""

import re


def rgba(v):
    v = v.strip()
    if m := re.fullmatch(r'#([0-9a-fA-F]{6})', v):
        return *(int(m[1][i : i + 2], 16) for i in (0, 2, 4)), 1.0
    if m := re.fullmatch(r'rgba?\(([^)]*)\)', v):
        x = [float(n) for n in re.split(r'[\s,/]+', m[1].strip())]
        return *x[:3], x[3] if len(x) > 3 else 1.0
    raise ValueError(f'not a colour: {v}')


def over(top, ground):
    a = top[3]
    return *(t * a + g * (1 - a) for t, g in zip(top[:3], ground[:3])), 1.0


def raw(data, theme, name):
    """A token's colour in a theme, aliases followed."""
    values = {t['name']: t['value'] for t in data['color']['tokens']}

    def look(n):
        v = values[n] if isinstance(values[n], str) else values[n][theme]
        m = re.fullmatch(r'\{([\w-]+)\}', v)
        return look(m[1]) if m else rgba(v)

    return look(name)


def resolve(data, theme, name):
    """The same, a translucent one laid over the theme's bg."""
    c = raw(data, theme, name)
    return c if c[3] == 1 else over(c, raw(data, theme, 'bg'))


def lum(c):
    def f(x):
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4

    r, g, b = (f(x / 255) for x in c[:3])
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def ratio(a, b):
    x, y = sorted((lum(a), lum(b)), reverse=True)
    return (x + 0.05) / (y + 0.05)


# Text pairs of vimado's own that fall short in some theme. The site gets a colour of its own for each: the token, moved
# toward black or white just until it reads: 4.6, as browsers round translucent grounds a little. (variable, token, what it must read against, ratio)
FIXES = [
    ('piece-bg', 'accent', ['accent-fg'], 4.6),
    ('pri-bg', 'primary', ['primary-fg'], 4.6),
    ('row-bg', 'row-active-bg', ['row-active-fg'], 4.6),
    ('clock-fill', 'clock-bg', ['clock-fg'], 4.6),
    ('mode-bg', 'mode-normal', ['bg'], 4.6),
    ('tag-fg', 'tag-fg-focus', ['tag-bg-focus/wibar-bg'], 4.6),
    ('aux-tag-fg', 'aux-tag-fg-focus', ['aux-tag-bg-focus/aux-bg'], 4.6),
    ('link', 'info', ['bg', 'surface-1', 'code', 'code/bg'], 4.6),
]
# What site.css puts on what: a new pair there needs a line here. a/b is a on top of b.
TEXT = {
    'bg': ['fg-1', 'fg-2', 'dim', 'ansi-bright-green', 'ansi-bright-red', 'ansi-bright-blue'],
    'surface-1': ['fg-1', 'fg-2', 'dim'],
    'surface-3': ['fg-1'],
    'surface-4': ['fg-1', 'fg-2', 'dim'],
    'code': ['fg-1'],
    'code/bg': ['fg-1'],
    'fg-1': ['bg'],
    'th': ['th-fg'],
    'wibar-bg': ['wibar-fg'],
    'wibar-fg': ['wibar-bg'],
    'task-bg-focus/wibar-bg': ['task-fg-focus'],
    'titlebar-bg': ['titlebar-fg'],
    'titlebar-bg-focus': ['titlebar-fg-focus'],
    'aux-bg': ['aux-fg', 'dim'],
    'aux-tag-bg-selected/aux-bg': ['aux-fg'],
    'surface-3/aux-bg': ['aux-fg'],
}
# large text, focus rings, the outlines of controls and marks
SHAPE = {
    'bg': ['accent', 'edge'],
    'surface-1': ['accent', 'edge'],
    'surface-4': ['accent'],
    'aux-bg': ['accent'],
    'launch-bg/wibar-bg': ['launch-fg'],
}
# names site.css defines per skin
SKIN = {
    'manga': {'dim': 'fg-3', 'edge': 'fg-1', 'th': 'fg-1', 'th-fg': 'bg'},
    'nahui': {'dim': 'fg-2', 'edge': 'fg-3', 'th': 'surface-2', 'th-fg': 'fg-2'},
}


def colour(data, theme, name):
    """A colour by the names above, laid over what it sits on."""
    top, _, ground = name.partition('/')
    if top == 'code':  # color-mix(surface-3 45%, transparent)
        return over((*resolve(data, theme, 'surface-3')[:3], 0.45), resolve(data, theme, ground or 'surface-1'))
    top = SKIN[theme.split('-')[0]].get(top, top)
    c = raw(data, theme, top)
    return c if c[3] == 1 else over(c, colour(data, theme, ground or 'bg'))


def readable(c, grounds, want):
    """c, or the nearest mix of it with black or white that reaches the ratio on every ground."""
    for k in range(101):
        for end in (0, 255):
            m = *(round(x + (end - x) * k / 100) for x in c[:3]), 1.0
            if all(ratio(m, g) >= want for g in grounds):
                return m
    raise ValueError(f'nothing reads on {grounds}')


def fixes(data, theme):
    return {v: readable(colour(data, theme, t), [colour(data, theme, g) for g in on], want) for v, t, on, want in FIXES}


def failures(data, themes):
    return [
        f'{th}: {fg} on {bg} is {q:.2f}, needs {want}'
        for th in themes
        for pairs, want in ((TEXT, 4.5), (SHAPE, 3))
        for bg, fgs in pairs.items()
        for fg in fgs
        if (q := ratio(colour(data, th, fg), colour(data, th, bg))) < want
    ]
