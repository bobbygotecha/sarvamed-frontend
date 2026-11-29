"""Condense a design artboard for hand-conversion: icons become named refs,
CSS noise is shortened. Usage: condense.py <file.html> <out.txt>
Icon registry: /home/claude/gen/icons.json (name -> svg markup), shared across screens."""
import re, sys, json, os, hashlib
REG = '/home/claude/gen/icons.json'
reg = json.load(open(REG)) if os.path.exists(REG) else {}
rev = {v: k for k, v in reg.items()}
s = open(sys.argv[1]).read()
s = s[s.index('<x-dc>'):]
s = re.sub(r'<helmet>.*?</helmet>', '', s, flags=re.S)
s = s.replace('</x-dc>', '')
def svg(m):
    raw = re.sub(r'\s+', ' ', m.group(0)).replace(' aria-hidden="true"', '')
    attrs = re.match(r'<svg([^>]*)>', raw).group(1)
    w = re.search(r'width="([\d.]+)"', attrs); h = re.search(r'height="([\d.]+)"', attrs)
    # icon identity ignores width/height so sizes can differ per use
    root = re.match(r'<svg[^>]*>', raw).group(0)
    key = re.sub(r' (width|height)="[\d.]+"', '', root) + raw[len(root):]
    if key not in rev:
        name = 'i' + hashlib.md5(key.encode()).hexdigest()[:6]
        reg[name] = key; rev[key] = name
    name = rev[key]
    return f'<ICON {name} {w.group(1) if w else "?"}x{h.group(1) if h else "?"}/>'
s = re.sub(r'<svg.*?</svg>', svg, s, flags=re.S)
s = re.sub(r'\s+', ' ', s)
s = re.sub(r'> <', '><', s)
s = re.sub(r' class="sm-[a-z -]+"', '', s)
s = s.replace('style="', 'S="').replace('cursor: pointer', '').replace('box-sizing: border-box; ', '')
s = s.replace('text-decoration: none; ', '').replace('font: inherit; ', '').replace('border: 0; ', '')
s = re.sub(r'<img src="/_blob/([0-9a-f]+)"', r'<img blob=\1', s)
open(sys.argv[2], 'w').write(s)
json.dump(reg, open(REG, 'w'))
print(len(s), 'chars;', len(reg), 'icons in registry')
