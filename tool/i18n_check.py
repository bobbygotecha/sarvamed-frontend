#!/usr/bin/env python3
"""Lists English text in the app that has no translation.

Finds every string literal in lib/ that a person could read, turns
interpolations into {0}, {1}... and asks the same question the app's tr()
asks at runtime: would this come out translated? Checks every language in
assets/i18n (hi.json, gu.json, ...). Exits 1 if anything wouldn't.

  python3 tool/i18n_check.py              # every language; exit 1 on gaps
  python3 tool/i18n_check.py gu --json    # one language's gaps as JSON

Text that is meant to stay as it is (medicine names, brands, units, sample
people) goes in tool/i18n_keep.txt, one per line. Files whose text never
reaches a Hindi screen (PDFs, sample backend data, debug) are listed in SKIP.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(ROOT, 'lib')
I18N = os.path.join(ROOT, 'assets', 'i18n')
KEEP = os.path.join(ROOT, 'tool', 'i18n_keep.txt')

# Not shown on Hindi screens.
SKIP = {
    'lib/native/kit/svgs_data.dart',  # icon data
    'lib/core/icons',  # icon data
    'lib/core/api/fake_api.dart',  # sample backend content: comes from the server
    'lib/partner/pharmacy/fake_pharmacy_api.dart',  # the Partner app's sample backend content
    'lib/partner/admin/fake_admin_api.dart',  # the same, for the admin screens
    'lib/core/api/http_api.dart',  # wire format
    'lib/core/api/server_compat.dart',  # wire format
    'lib/data/models/api_models.dart',  # sample backend content and wire format
    'lib/native/share/pdf_kit.dart',  # PDFs stay English (no Devanagari shaping in PDFs)
    'lib/partner/pharmacy/slip_pdf.dart',  # the packing slip PDF, English like the other PDFs
    'lib/native/share/report_share.dart',  # PDFs; its share text is checked below
    'lib/native/share/rx_share.dart',
    'lib/native/share/emergency_share.dart',
    'lib/native/share/widget_shot.dart',
    'lib/core/reporting.dart',  # logs
    'lib/native/registry.dart',  # route names
    'lib/core/router',  # route paths
    'lib/core/config',
}
# Functions in skipped files whose text IS shown: the share messages.
CHECK_ANYWAY = {
    'lib/native/share/report_share.dart': ['reportShareText', '_flagWord'],
    'lib/native/share/rx_share.dart': ['rxShareText'],
}

# Calls whose string arguments are never shown.
NOT_TEXT_CALL = re.compile(
    r'(?:\bgo|\bSv|\bIconTile|\bValueKey|\bKey|\bdebugPrint|\bprint|\bRegExp|\bDateFormat|\bAssetSource|\bAssetImage|'
    r'Image\.asset|\bgetString|\bsetString|\bgetBool|\bsetBool|\bgetInt|\bsetInt|\bremove|\bMethodChannel|\binvokeMethod|'
    r'\bUri\.parse|\bopenUrl|\bpushNamed|\bcontext\.go|\brouter\.go|\bsvgWithText|\bFontFeature|\bwithOpacity|'
    r'\blog|\bLogger|\bStateError|\bArgumentError|\bUnimplementedError|\bPlatformException|\bsaveWidgetData|'
    r'\bHomeWidget\.\w+|\bnamedGroup|\bpersonAvatar|\bfontFamily|\bpackage)\s*\(\s*$'
)
NOT_TEXT_BEFORE = re.compile(
    r'(?:(?<=[\w\)\]])\[\s*|==\s*|!=\s*|\bcase\s+|\bkey:\s*|\bid:\s*|\broute:\s*|\bicon:\s*|\bto:\s*|\bfontFamily:\s*|'
    r'\bimport\s+|\bexport\s+|\bpart\s+|\bcontains\(\s*|\bstartsWith\(\s*|\bendsWith\(\s*|\bsplit\(\s*|'
    r'\breplaceAll\(\s*|\bjoin\(\s*|\bheroTag:\s*|\btag:\s*|\bsemanticsIdentifier:\s*)$'
)


def literals(src):
    """Yields (offset, text, has_interp) for each string literal, with
    adjacent literals ('a' 'b') joined as Dart does."""
    i, n = 0, len(src)
    out = []
    while i < n:
        c = src[i]
        if src.startswith('//', i):
            j = src.find('\n', i)
            i = n if j < 0 else j
            continue
        if src.startswith('/*', i):
            j = src.find('*/', i + 2)
            i = n if j < 0 else j + 2
            continue
        raw = c == 'r' and i + 1 < n and src[i + 1] in '\'"' and (i == 0 or not (src[i - 1].isalnum() or src[i - 1] == '_'))
        if c in '\'"' or raw:
            start = i
            if raw:
                i += 1
            q = src[i]
            triple = src.startswith(q * 3, i)
            end = q * 3 if triple else q
            i += 3 if triple else 1
            parts, interp, depth = [], 0, 0
            buf = []
            while i < n:
                if not raw and src[i] == '\\':
                    nx = src[i + 1]
                    buf.append({'n': '\n', 't': '\t'}.get(nx, nx))
                    i += 2
                    continue
                if src.startswith(end, i):
                    i += len(end)
                    break
                if not raw and src[i] == '$':
                    if src[i + 1] == '{':
                        j, d = i + 2, 1
                        while j < n and d:
                            if src[j] == '{':
                                d += 1
                            elif src[j] == '}':
                                d -= 1
                            elif src[j] in '\'"':
                                # skip a nested string
                                qq = src[j]
                                j += 1
                                while j < n and src[j] != qq:
                                    j += 2 if src[j] == '\\' else 1
                            j += 1
                        buf.append('{%d}' % interp)
                        interp += 1
                        i = j
                        continue
                    m = re.match(r'\$[A-Za-z_]\w*', src[i:])
                    if m:
                        buf.append('{%d}' % interp)
                        interp += 1
                        i += len(m.group(0))
                        continue
                if not triple and src[i] == '\n':
                    break
                buf.append(src[i])
                i += 1
            text = ''.join(buf)
            # join with an adjacent literal
            if out and out[-1][3] is not None and src[out[-1][3]:start].strip() == '':
                po, pt, pi, _ = out[-1]
                # renumber this literal's placeholders after the previous ones
                k = len(re.findall(r'\{\d\}', pt))
                text = re.sub(r'\{(\d)\}', lambda m: '{%d}' % (int(m.group(1)) + k), text)
                out[-1] = (po, pt + text, pi or interp > 0, i)
            else:
                out.append((start, text, interp > 0, i))
            continue
        i += 1
    return [(o, t, h) for o, t, h, _ in out]


def readable(t):
    s = t.strip()
    if not re.search(r'[A-Za-z]{2}', re.sub(r'\{\d\}', '', s)):
        return False
    if ' ' not in s:
        if re.fullmatch(r'[a-z_][A-Za-z0-9_.]*', s):  # keys, identifiers
            return False
        if re.fullmatch(r'[A-Z][a-z0-9]+(?:[A-Z][A-Za-z0-9]*)+', s):  # RouteNames
            return False
        if re.fullmatch(r'k[0-9a-f]{6}', s):  # icon ids
            return False
        if re.search(r'[/\\:@<>=]|\.(?:dart|png|webp|svg|json|wav|ttf|otf|jpg)$', s):
            return False
        if re.fullmatch(r'[A-Z_]{2,}[0-9_]*', s) and '_' in s:
            return False
    if s.startswith(('http', 'package:', 'assets/', 'dart:', '#/', '<svg', 'x-apple', 'app-settings', 'tel:', 'mailto:')):
        return False
    if re.search(r'[\^\\]\w|\(\?|\[\^', s):  # regex
        return False
    return True


def func_spans(src, names):
    spans = []
    for nm in names:
        for m in re.finditer(r'\b' + nm + r'\s*\(', src):
            # find the body start
            j = src.find('{', m.end())
            arrow = src.find('=>', m.end())
            if arrow >= 0 and (j < 0 or arrow < j):
                k = src.find(';\n', arrow)
                spans.append((m.start(), k))
                continue
            d, k = 0, j
            while k < len(src):
                if src[k] == '{':
                    d += 1
                elif src[k] == '}':
                    d -= 1
                    if d == 0:
                        break
                k += 1
            spans.append((m.start(), k))
    return spans


class _Keep:
    def __init__(self, words, patterns):
        self.words, self.patterns = words, patterns

    def __contains__(self, s):
        return s in self.words or any(p.fullmatch(s) for p in self.patterns)


def load_tr(lang):
    hi = json.load(open(os.path.join(I18N, lang + '.json'), encoding='utf-8'))
    templates = []
    for k in sorted((k for k in hi if '{0}' in k), key=lambda k: -len(re.sub(r'\{\d\}', '', k))):
        v = hi[k]
        if True:
            pat = re.sub(r'\\\{(\d)\\\}', lambda m: '(?P<g%s>.+?)' % m.group(1), re.escape(k))
            templates.append((re.compile('^' + pat + '$', re.S), k))
    return hi, templates


def make_ok(hi, templates, keep):
    memo = {}

    def ok(s):
        if s in memo:
            return memo[s]
        memo[s] = True  # guards recursion
        st = s.strip()
        r = (
            not re.search(r'[A-Za-z]{2}', re.sub(r'\{\d\}', '', st))  # only values, numbers, symbols
            or s in hi
            or st in keep
            or s in keep
        )
        if not r and '\n' in s:
            # shared messages are translated line by line
            r = all(ok(l) for l in s.split('\n') if l.strip())
        if not r:
            # like tr(): rules across " · " first, else each part on its own;
            # otherwise any rule that fits and whose parts all translate
            dotted = ' · ' in s
            for rx, key in templates:
                if dotted and ' · ' not in key:
                    continue
                m = rx.match(s)
                if m and all(ok(g) for g in m.groups()):
                    r = True
                    break
            if not r and dotted:
                r = all(ok(p) for p in s.split(' · '))
        memo[s] = r
        return r

    return ok


def scan(lang='hi'):
    hi, templates = load_tr(lang)
    keep, keep_re = set(), []
    if os.path.exists(KEEP):
        for line in open(KEEP, encoding='utf-8'):
            line = line.rstrip('\n')
            if not line or line.startswith('#'):
                continue
            if line.startswith('re:'):
                keep_re.append(re.compile(line[3:]))
            else:
                keep.add(line.replace('\\n', '\n'))
    keep = _Keep(keep, keep_re)
    ok = make_ok(hi, templates, keep)
    gaps = {}
    for dp, _, fs in os.walk(LIB):
        for f in fs:
            if not f.endswith('.dart') or f.endswith('.g.dart'):
                continue
            p = os.path.join(dp, f)
            rel = os.path.relpath(p, ROOT)
            src = open(p, encoding='utf-8').read()
            skipped = any(rel == s or rel.startswith(s + '/') for s in SKIP)
            spans = func_spans(src, CHECK_ANYWAY.get(rel, [])) if skipped else None
            if skipped and not spans:
                continue
            for off, text, _ in literals(src):
                if spans is not None and not any(a <= off <= b for a, b in spans):
                    continue
                line_start = src.rfind('\n', 0, off) + 1
                before = src[line_start:off]
                if before.lstrip().startswith(('import ', 'export ', 'part ', '@')):
                    continue
                if NOT_TEXT_BEFORE.search(before) or NOT_TEXT_CALL.search(before):
                    continue
                if '// i18n: keep' in src[off:src.find('\n', off)]:
                    continue
                shown = re.search(r'\b(?:T|R|tr|trn|Pill|Label|toast)\(\s*(?:context,\s*|c,\s*)?$', before)
                if not readable(text) and not (shown and re.fullmatch(r'[a-z]{2,}', text)):
                    continue
                if ok(text):
                    continue
                ln = src.count('\n', 0, off) + 1
                gaps.setdefault(text, []).append('%s:%d' % (rel, ln))
    return gaps


if __name__ == '__main__':
    langs = [a for a in sys.argv[1:] if not a.startswith('-')] or sorted(
        f[:-5] for f in os.listdir(I18N) if f.endswith('.json'))
    failed = False
    for lang in langs:
        gaps = scan(lang)
        failed = failed or bool(gaps)
        if '--json' in sys.argv:
            print(json.dumps(sorted(gaps), ensure_ascii=False, indent=1))
        else:
            for t in sorted(gaps):
                print('%s  %-60s %s' % (lang, json.dumps(t, ensure_ascii=False)[:60], ', '.join(gaps[t][:2])))
            print('%s: %d English strings with no translation.' % (lang, len(gaps)), file=sys.stderr)
    sys.exit(1 if failed else 0)
