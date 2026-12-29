"""Reads the ADRs of origin/docs/adr: status and relations from the front matter, the rest as written."""

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def git(*args):
    r = subprocess.run(['git', '-C', str(ROOT), *args], capture_output=True, text=True)
    if r.returncode:
        sys.exit(
            f'git {" ".join(args)}: {r.stderr.strip()}\nThe build reads origin/* branches: use a full clone, or git fetch origin.'
        )
    return r.stdout


SAY = {'supersedes': 'replaces it', 'amends': 'amends it', 'extends': 'extends it'}


def load():
    out = {}
    for f in git('ls-tree', '--name-only', 'origin/docs/adr').split():
        if not re.match(r'\d{4}-.*\.md$', f):
            continue
        _, fm, t = git('show', f'origin/docs/adr:{f}').split('---\n', 2)
        t = t.lstrip()
        n = f[:4]
        meta = dict(l.split(': ', 1) for l in fm.strip().split('\n'))
        assert set(meta) <= {'status', 'superseded-by', *SAY}, (n, meta)
        nums = lambda k: [f'{int(x):04}' for x in re.findall(r'\d+', meta.get(k, ''))]
        defs = dict(re.findall(r'^\[([^\]]+)\]: (\S+)$', t, re.M))
        t = re.sub(r'^\[[^\]]+\]: \S+\n?', '', t, flags=re.M)
        t = re.sub(r'\[([^\[\]]+)\]\[([^\]]+)\]', lambda m: f'[{m[1]}]({defs[m[2]]})', t)
        st = re.search(r'^## Status\n+(.*?)\n+(?=## )', t, re.S | re.M)
        out[n] = dict(
            n=n,
            file=f,
            title=re.match(r'# \d+\. (.*)', t)[1],
            date=re.search(r'^Date: (\S+)', t, re.M)[1],
            label=meta['status'].capitalize(),
            status=st[1],
            body=t[st.end() :],
            sup=(nums('superseded-by') or [None])[0],
            rel=[(v, k) for v in SAY for k in nums(v)],
            by=[],
        )
    for a in out.values():
        for v, k in a['rel']:
            out[k]['by'].append((a['n'], SAY[v]))
        if a['sup'] and ('supersedes', a['n']) not in out[a['sup']]['rel']:
            print('one-sided:', a['n'], a['sup'])
    return out
