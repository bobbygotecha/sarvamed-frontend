"""icons.json (from condense.py) -> lib/core/icons/sm_icon_data.dart"""
import json
reg = json.load(open('/home/claude/gen/icons.json'))
out = ["// GENERATED from the design canvas by tool/gen_icons.py. Do not edit by hand.",
       "// ignore_for_file: lines_longer_than_80_chars", "",
       "/// Original SVG markup for every icon used in the design (keyed by id).",
       "const Map<String, String> smIconSvgs = {"]
for k, v in reg.items():
    out.append(f"  '{k}': r'''{v}''',")
out.append("};")
open('/home/claude/sarvamed-frontend/lib/core/icons/sm_icon_data.dart', 'w').write('\n'.join(out) + '\n')
print(len(reg), 'icons')
