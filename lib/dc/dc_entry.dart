import 'dc_node.dart';
import 'dc_widgets.dart' show dcFieldText;

/// State of the sign-in screens, which the designs show but do not hold.
int dcLoginSlide = 0;
int dcLoginVisit = 0;
bool dcLoginHold = false;

/// The number the code was sent to (10 digits).
String dcLoginMobile = '';

const phoneFieldKey = 'tel/10/98765 43210';
const otpFieldKey = 'text/6/';

const _slideCount = 4;

/// Width of the screen the carousel slides fill.
double dcViewWidth = 390;

/// The wordmark is one picture in the design, but its pill halves and its two
/// words move on their own: draw each group as its own layer so each can animate.
void _splitWordmark(DcNode root) {
  DcNode? mark;
  root.visit((n) {
    if (mark == null && !n.isText && n.tag == 'svg' && (n.svg ?? '').contains('aria-label="SarvaMed"')) mark = n;
  });
  final n = mark;
  final parent = n?.parent;
  if (n == null || parent == null) return;
  final src = n.svg!;
  final open = RegExp(r'<svg[^>]*>').firstMatch(src)!;
  final inner = src.substring(open.end, src.lastIndexOf('</svg>'));
  final groups = <String>[];
  var depth = 0, start = 0;
  for (final m in RegExp(r'<g[\s>]|</g>').allMatches(inner)) {
    if (m.group(0)!.startsWith('</')) {
      depth--;
      if (depth == 0) groups.add(inner.substring(start, m.end));
    } else {
      if (depth == 0) start = m.start;
      depth++;
    }
  }
  if (groups.length != 4) return;
  const anims = [
    'spSa 6s cubic-bezier(.2,.8,.2,1) infinite',
    'spPL 6s cubic-bezier(.22,.8,.2,1) infinite',
    'spPR 6s cubic-bezier(.22,.8,.2,1) infinite',
    'spMed 6s cubic-bezier(.2,.8,.2,1) infinite',
  ];
  final head = src.substring(open.start, open.end).replaceFirst('>', ' style="display:block;overflow:visible">');
  final layers = [
    for (var i = 0; i < 4; i++)
      {
        't': 'div',
        's': 'position: absolute; left: 0; top: 0; width: 272px; height: 82px; animation: ${anims[i]}',
        'c': [
          {'t': 'svg', 's': 'display: block', 'x': '$head${groups[i]}</svg>'},
        ],
      },
  ];
  final w = DcNode.fromJson({
    't': 'div',
    's': 'position: relative; width: 272px; height: 82px; flex: none',
    'c': layers,
  });
  final i = parent.children.indexOf(n);
  parent.children[i] = w;
  w.parent = parent;
}

DcNode? _find(DcNode root, bool Function(DcNode n) f) {
  DcNode? hit;
  root.visit((n) {
    if (hit == null && !n.isText && f(n)) hit = n;
  });
  return hit;
}

List<DcNode> _elems(DcNode n) => n.children.where((c) => !c.isText).toList();

/// Changes to a freshly loaded entry screen that must exist before the first
/// frame (the design is shown filled in with sample text).
void dcPrepareEntry(String screen, DcNode root) {
  if (screen == 'SplashSwara') _splitWordmark(root);
  if (screen != 'AnimLogin' && screen != 'AnimLoginOtp') return;
  final input = _find(root, (n) => n.tag == 'input');
  if (input != null) input.attrs['value'] = '';
  _wrapFloat(root);
  _langButton(root);
  if (screen == 'AnimLogin') dcLoginSlide = 0;
  _bindCarousel(root);
  if (screen == 'AnimLoginOtp') _bindOtp(root);
}

/// Re-applies live state (idempotent).
void dcBindEntry(String screen, DcNode root) {
  if (screen != 'AnimLogin' && screen != 'AnimLoginOtp') return;
  _bindCarousel(root);
  if (screen == 'AnimLoginOtp') _bindOtp(root);
}

/// The picture floats on its own layer so its entrance and its float can both run.
void _wrapFloat(DcNode root) {
  root.visit((n) {
    if (n.isText || n.tag != 'img') return;
    final p = n.parent;
    if (p == null || p.attrs['data-float'] != null) return;
    final w = DcNode.fromJson({
      't': 'div',
      'a': {'data-float': '1'},
      's': 'position: relative; width: 168px; height: 168px',
    });
    final i = p.children.indexOf(n);
    p.children[i] = w;
    w.parent = p;
    w.children.add(n);
    n.parent = w;
  });
}

DcNode? _track(DcNode root) =>
    _find(root, (n) => (n.css['transform'] ?? '').startsWith('translateX') && (n.css['transition'] ?? '').startsWith('transform'));

void _bindCarousel(DcNode root) {
  final track = _track(root);
  if (track == null) return;
  final slide = dcLoginSlide % _slideCount;
  track.css['transform'] = 'translateX(${-slide * dcViewWidth}px)';
  final run = '$slide-$dcLoginVisit';
  final slides = _elems(track);
  for (final sl in slides) {
    sl.css['width'] = '${dcViewWidth}px';
  }
  for (var s = 0; s < slides.length; s++) {
    final on = s == slide;
    final parts = _elems(slides[s]);
    if (parts.length < 2) continue;
    final hero = _elems(parts[0]);
    final text = _elems(parts[1]);
    void set(DcNode n, String? anim) {
      if (anim == null || !on) {
        n.css.remove('animation');
        n.attrs.remove('data-run');
      } else {
        n.css['animation'] = anim;
        n.attrs['data-run'] = run;
      }
    }

    const ease = 'cubic-bezier(.2,.8,.2,1)';
    for (final h in hero) {
      if (h.tag == 'div' && h.attrs['data-float'] != null) {
        final img = _elems(h).first;
        set(img, 'wtIn .6s $ease both');
        h.css['animation'] = 'smFloat 6s ease-in-out .6s infinite';
      }
    }
    final chips = hero.where((h) => h.tag == 'span' && h.css['z-index'] == '2').toList();
    for (var c = 0; c < chips.length; c++) {
      set(chips[c], 'wtChip .5s cubic-bezier(.2,.9,.3,1.2) ${c == 0 ? '.25s' : '.4s'} both');
    }
    for (var t = 0; t < text.length; t++) {
      set(text[t], 'wtIn .5s $ease ${t == 0 ? '' : '${t * 0.06}s '}both');
    }
  }
  // progress bars
  final bars = <DcNode>[];
  root.visit((n) {
    if (!n.isText && n.tag == 'button' && (n.attrs['aria-label'] ?? '').startsWith('Show slide')) bars.add(n);
  });
  for (var b = 0; b < bars.length; b++) {
    final i = _elems(bars[b]).firstOrNull;
    if (i == null) continue;
    if (b < slide || (b == slide && dcLoginHold)) {
      i.css['transform'] = 'scaleX(1)';
      i.css.remove('animation');
      i.attrs.remove('data-run');
    } else if (b == slide) {
      i.css['transform'] = 'scaleX(0)';
      i.css['animation'] = 'wtFill 3.8s linear both';
      i.attrs['data-run'] = run;
    } else {
      i.css['transform'] = 'scaleX(0)';
      i.css.remove('animation');
      i.attrs.remove('data-run');
    }
  }
}

void _bindOtp(DcNode root) {
  final mobile = dcLoginMobile;
  if (mobile.length == 10) {
    final pretty = '+91 ${mobile.substring(0, 5)} ${mobile.substring(5)}';
    root.visit((n) {
      if (!n.isText) return;
      final cur = (n.orig ?? n.text!).trim();
      if (cur == '+91 98765 43210') {
        n.orig ??= n.text;
        n.text = pretty;
      }
    });
  }
  final code = dcFieldText[otpFieldKey] ?? '';
  final grid = _find(root, (n) => (n.css['grid-template-columns'] ?? '').startsWith('repeat(6'));
  if (grid == null) return;
  final boxes = _elems(grid).where((n) => n.tag == 'div').toList();
  for (var k = 0; k < boxes.length; k++) {
    final b = boxes[k];
    final has = k < code.length;
    final current = k == code.length.clamp(0, 5);
    b.css['background'] = current ? '#FFFFFF' : '#F4F6FA';
    b.css['border'] = current
        ? '2px solid #193A65'
        : has
            ? '1px solid #93A7C4'
            : '1px solid #CCD6E4';
    b.children.clear();
    if (has) {
      final t = DcNode.fromJson(code[k]);
      t.parent = b;
      b.children.add(t);
    }
  }
}

/// The language pill is a button: a tap opens the language screen.
void _langButton(DcNode root) {
  root.visit((n) {
    if (!n.isText && n.tag == 'span' && n.plainText.startsWith('English') && n.plainText.contains('हिन्दी')) {
      n.attrs['data-tap'] = '1';
      n.attrs['aria-label'] = 'Change language';
    }
  });
}
