#!/usr/bin/env python3
"""Every API call in lib/ must be a route in docs/api/openapi.json.

Finds `send('METHOD', '/path'...)`, `getMap('/path')`, `getList('/path')` and
`getItems('/path')` calls, turns `$x` and `${...}` into wildcards, and checks
each one against the contract. Paths under /_sim are the sample server's own.
Exit 1 lists the calls with no matching route.
"""
import json, re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = json.load(open(ROOT / 'docs/api/openapi.json'))
METHODS = ('get', 'post', 'put', 'patch', 'delete')
routes = [(m.upper(), [s for s in p.strip('/').split('/')])
          for p, v in spec['paths'].items() for m in v if m in METHODS]

CALL = re.compile(r"""\.(send|getMap|getList|getItems)\(\s*(?:'([A-Z]+)'\s*,\s*)?'(/[^']*)'""")


def segs(path):
    path = re.sub(r'\$\{[^}]*\}', '\0', path)
    path = re.sub(r'\$[A-Za-z_]\w*', '\0', path)
    return path.split('?')[0].strip('/').split('/')


def matches(method, parts):
    for m, rp in routes:
        if m != method or len(rp) != len(parts):
            continue
        if all(a == b or '\0' in a or (b.startswith('{') and b.endswith('}')) for a, b in zip(parts, rp)):
            return True
    return False


bad, n = [], 0
for f in sorted((ROOT / 'lib').rglob('*.dart')):
    text = f.read_text()
    for mo in CALL.finditer(text):
        fn, method, path = mo.groups()
        if path.startswith('/_sim'):
            continue
        method = method or 'GET'
        n += 1
        if not matches(method, segs(path)):
            line = text.count('\n', 0, mo.start()) + 1
            bad.append(f'{f.relative_to(ROOT)}:{line}  {method} {path}')

if bad:
    print(f'{len(bad)} of {n} API calls are not in docs/api/openapi.json:')
    print('\n'.join(bad))
    sys.exit(1)
print(f'All {n} API calls match the contract.')
