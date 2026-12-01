// Piksel-art yüz üretici — `assets/drawFaces.py` (v4) dosyasının 1:1 Dart portu.
//
// 96x96 RGBA piksel üretir. Çizim tamamen deterministiktir: aynı yüz
// özellikleri + UID + yaş her zaman aynı görüntüyü verir.
//
// Not: Python referans çıktısıyla piksel piksel karşılaştırılabilmesi için
// renk karıştırma, tam sayı yuvarlama ve rastgele sayı üretimi Python
// semantiğiyle birebir uygulanmıştır.

import 'dart:math' as math;
import 'dart:typed_data';

import '../entities/player_face.dart';

const int faceGrid = 96;
const double _axis = faceGrid / 2;
const int _faceTop = 26;

class Rgba {
  final int r;
  final int g;
  final int b;
  final int a;
  const Rgba(this.r, this.g, this.b, this.a);
}

const Rgba _transparent = Rgba(0, 0, 0, 0);
const Rgba _whiteEye = Rgba(244, 244, 248, 255);

class _SkinPalette {
  final Rgba main;
  final Rgba shade;
  final Rgba hi;
  final Rgba outline;
  const _SkinPalette(this.main, this.shade, this.hi, this.outline);
}

const Map<String, _SkinPalette> _skinPalette = {
  'porcelain': _SkinPalette(
    Rgba(248, 218, 198, 255),
    Rgba(216, 174, 150, 255),
    Rgba(255, 234, 218, 255),
    Rgba(68, 42, 34, 255),
  ),
  'light_tan': _SkinPalette(
    Rgba(232, 185, 148, 255),
    Rgba(196, 144, 108, 255),
    Rgba(245, 206, 174, 255),
    Rgba(58, 36, 25, 255),
  ),
  'olive': _SkinPalette(
    Rgba(214, 168, 118, 255),
    Rgba(176, 128, 82, 255),
    Rgba(230, 188, 140, 255),
    Rgba(52, 34, 20, 255),
  ),
  'medium_tan': _SkinPalette(
    Rgba(198, 138, 86, 255),
    Rgba(160, 102, 56, 255),
    Rgba(218, 162, 112, 255),
    Rgba(46, 26, 16, 255),
  ),
  'bronze': _SkinPalette(
    Rgba(170, 112, 62, 255),
    Rgba(130, 78, 38, 255),
    Rgba(192, 134, 82, 255),
    Rgba(40, 22, 12, 255),
  ),
  'dark_tan': _SkinPalette(
    Rgba(142, 84, 36, 255),
    Rgba(104, 58, 22, 255),
    Rgba(168, 108, 56, 255),
    Rgba(32, 18, 10, 255),
  ),
  'deep_dark': _SkinPalette(
    Rgba(76, 44, 24, 255),
    Rgba(50, 28, 15, 255),
    Rgba(98, 60, 36, 255),
    Rgba(18, 11, 7, 255),
  ),
  'ebony': _SkinPalette(
    Rgba(60, 34, 22, 255),
    Rgba(38, 21, 13, 255),
    Rgba(82, 50, 32, 255),
    Rgba(14, 8, 6, 255),
  ),
};

class _HairPalette {
  final Rgba main;
  final Rgba dark;
  final Rgba hi;
  const _HairPalette(this.main, this.dark, this.hi);
}

const Map<String, _HairPalette> _hairPalette = {
  'black': _HairPalette(
    Rgba(32, 31, 31, 255),
    Rgba(14, 14, 14, 255),
    Rgba(72, 70, 76, 255),
  ),
  'dark_brown': _HairPalette(
    Rgba(78, 48, 28, 255),
    Rgba(48, 28, 15, 255),
    Rgba(112, 74, 44, 255),
  ),
  'light_brown': _HairPalette(
    Rgba(142, 92, 50, 255),
    Rgba(102, 62, 32, 255),
    Rgba(178, 124, 74, 255),
  ),
  'blonde': _HairPalette(
    Rgba(220, 180, 92, 255),
    Rgba(176, 134, 54, 255),
    Rgba(246, 216, 140, 255),
  ),
  'red': _HairPalette(
    Rgba(172, 56, 42, 255),
    Rgba(120, 34, 24, 255),
    Rgba(208, 92, 70, 255),
  ),
  'auburn': _HairPalette(
    Rgba(122, 54, 32, 255),
    Rgba(84, 34, 20, 255),
    Rgba(160, 84, 52, 255),
  ),
  'grey': _HairPalette(
    Rgba(150, 152, 158, 255),
    Rgba(104, 106, 114, 255),
    Rgba(192, 194, 200, 255),
  ),
  'white': _HairPalette(
    Rgba(222, 222, 226, 255),
    Rgba(168, 170, 178, 255),
    Rgba(246, 246, 250, 255),
  ),
  'platinum': _HairPalette(
    Rgba(238, 224, 178, 255),
    Rgba(192, 178, 130, 255),
    Rgba(252, 244, 208, 255),
  ),
};

class _BeardPalette {
  final Rgba main;
  final Rgba dark;
  const _BeardPalette(this.main, this.dark);
}

const Map<String, _BeardPalette> _beardPalette = {
  'black': _BeardPalette(Rgba(32, 31, 31, 255), Rgba(14, 14, 14, 255)),
  'dark_brown': _BeardPalette(Rgba(78, 48, 28, 255), Rgba(48, 28, 15, 255)),
  'light_brown': _BeardPalette(Rgba(142, 92, 50, 255), Rgba(102, 62, 32, 255)),
  'red': _BeardPalette(Rgba(172, 56, 42, 255), Rgba(120, 34, 24, 255)),
  'grey': _BeardPalette(Rgba(170, 174, 180, 255), Rgba(124, 128, 136, 255)),
  'blonde': _BeardPalette(Rgba(204, 164, 84, 255), Rgba(158, 118, 50, 255)),
  'white': _BeardPalette(Rgba(224, 224, 228, 255), Rgba(172, 174, 182, 255)),
};

const Map<String, Rgba> _eyeColors = {
  'dark': Rgba(60, 44, 34, 255),
  'brown': Rgba(110, 68, 36, 255),
  'hazel': Rgba(140, 110, 50, 255),
  'green': Rgba(72, 132, 90, 255),
  'blue': Rgba(74, 120, 184, 255),
  'grey': Rgba(128, 140, 154, 255),
  'amber': Rgba(170, 112, 40, 255),
};

const Rgba _jersey = Rgba(200, 40, 46, 255);
const Rgba _jerseyDark = Rgba(146, 24, 34, 255);
const Rgba _jerseyHi = Rgba(226, 80, 84, 255);
const Rgba _collar = Rgba(240, 240, 244, 255);

// Işık: sol-üst-ön
const double _lx = -0.496;
const double _ly = -0.447;
const double _lz = 0.745;

const List<List<int>> _bayer = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5],
];

// ---------------------------------------------------------------------------
// Renk / matematik yardımcıları
// ---------------------------------------------------------------------------

Rgba _mix(Rgba a, Rgba b, double t) {
  return Rgba(
    (a.r + (b.r - a.r) * t).toInt(),
    (a.g + (b.g - a.g) * t).toInt(),
    (a.b + (b.b - a.b) * t).toInt(),
    255,
  );
}

Rgba _dark(Rgba c, double f) {
  return Rgba((c.r * f).toInt(), (c.g * f).toInt(), (c.b * f).toInt(), c.a);
}

Rgba _alpha(Rgba c, int a) => Rgba(c.r, c.g, c.b, a);

double _interp(List<List<double>> points, double v) {
  if (v <= points.first[0]) return points.first[1];
  for (var i = 0; i + 1 < points.length; i++) {
    final a = points[i];
    final b = points[i + 1];
    if (v <= b[0]) {
      return a[1] + (b[1] - a[1]) * (v - a[0]) / (b[0] - a[0]);
    }
  }
  return points.last[1];
}

/// Python `round()`: yarım değerlerde çift sayıya yuvarlar.
int _pyRound(double v) {
  final floor = v.floorToDouble();
  final diff = v - floor;
  if (diff > 0.5) return floor.toInt() + 1;
  if (diff < 0.5) return floor.toInt();
  final i = floor.toInt();
  return i.isEven ? i : i + 1;
}

Rgba _pick(List<Rgba> ramp, double lum, int x, int y) {
  final n = ramp.length;
  final f = math.max(0.0, math.min(0.999, lum)) * (n - 1);
  final lo = f.toInt();
  final frac = f - lo;
  final thr = (_bayer[y & 3][x & 3] + 0.5) / 16;
  return (frac > thr && lo + 1 < n) ? ramp[lo + 1] : ramp[lo];
}

List<Rgba> _skinRamp(String skin) {
  final p = _skinPalette[skin] ?? _skinPalette['medium_tan']!;
  return [
    _dark(p.shade, 0.80),
    p.shade,
    p.main,
    _mix(p.main, p.hi, 0.55),
    p.hi,
  ];
}

double _sphereLum(double nx, double ny) {
  final nz = math.sqrt(math.max(0.0, 1 - nx * nx - ny * ny));
  final d = nx * _lx + ny * _ly + nz * _lz;
  return math.max(0.0, math.min(1.0, 0.5 + (d - 0.745) * 0.7));
}

class _EllipsePixel {
  final int x;
  final int y;
  final double nx;
  final double ny;
  const _EllipsePixel(this.x, this.y, this.nx, this.ny);
}

Iterable<_EllipsePixel> _ellipsePixels(
  double cx,
  double cy,
  double rx,
  double ry,
) sync* {
  for (int y = (cy - ry).toInt() - 1; y <= (cy + ry).toInt() + 1; y++) {
    for (int x = (cx - rx).toInt() - 1; x <= (cx + rx).toInt() + 1; x++) {
      final nx = (x + 0.5 - cx) / rx;
      final ny = (y + 0.5 - cy) / ry;
      if (nx * nx + ny * ny <= 1.0) {
        yield _EllipsePixel(x, y, nx, ny);
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Tuval
// ---------------------------------------------------------------------------

class PixelCanvas {
  final int size;
  final List<Rgba> _grid;

  PixelCanvas([this.size = faceGrid])
    : _grid = List<Rgba>.filled(size * size, _transparent);

  void set(int x, int y, Rgba color) {
    if (x < 0 || x >= size || y < 0 || y >= size || color.a == 0) return;
    final index = y * size + x;
    final bg = _grid[index];
    if (color.a == 255 || bg.a == 0) {
      _grid[index] = color;
      return;
    }
    final a = color.a / 255.0;
    _grid[index] = Rgba(
      (color.r * a + bg.r * (1 - a)).toInt(),
      (color.g * a + bg.g * (1 - a)).toInt(),
      (color.b * a + bg.b * (1 - a)).toInt(),
      math.max(bg.a, color.a),
    );
  }

  void sym(int x, int y, Rgba color) {
    set(x, y, color);
    set(size - 1 - x, y, color);
  }

  void line(double x0, double y0, double x1, double y1, Rgba color) {
    final n = math.max((x1 - x0).abs(), (y1 - y0).abs()).toInt() * 2 + 1;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      set((x0 + (x1 - x0) * t).toInt(), (y0 + (y1 - y0) * t).toInt(), color);
    }
  }

  void outline({double factor = 0.30}) {
    final s = size;
    final add = <int, Rgba>{};
    for (var y = 0; y < s; y++) {
      for (var x = 0; x < s; x++) {
        if (_grid[y * s + x].a != 0) continue;
        final cols = <Rgba>[];
        final neighbours = [
          [x - 1, y],
          [x + 1, y],
          [x, y - 1],
          [x, y + 1],
        ];
        for (final n in neighbours) {
          final nx = n[0];
          final ny = n[1];
          if (nx >= 0 && nx < s && ny >= 0 && ny < s) {
            final c = _grid[ny * s + nx];
            if (c.a >= 128) cols.add(c);
          }
        }
        if (cols.isNotEmpty) {
          final n = cols.length;
          add[y * s + x] = Rgba(
            (cols.fold<int>(0, (sum, c) => sum + c.r) / n * factor).toInt(),
            (cols.fold<int>(0, (sum, c) => sum + c.g) / n * factor).toInt(),
            (cols.fold<int>(0, (sum, c) => sum + c.b) / n * factor).toInt(),
            255,
          );
        }
      }
    }
    add.forEach((index, c) => _grid[index] = c);
  }

  Uint8List toRgbaBytes() {
    final bytes = Uint8List(size * size * 4);
    for (var i = 0; i < _grid.length; i++) {
      final c = _grid[i];
      bytes[i * 4] = c.r;
      bytes[i * 4 + 1] = c.g;
      bytes[i * 4 + 2] = c.b;
      bytes[i * 4 + 3] = c.a;
    }
    return bytes;
  }
}

// ---------------------------------------------------------------------------
// Python random.Random (MT19937) — sadece çil konumları için gerekli
// ---------------------------------------------------------------------------

class _PyRandom {
  final List<int> _mt = List<int>.filled(624, 0);
  int _mti = 625;

  _PyRandom(int seed) {
    _initByArray([seed & 0xffffffff]);
  }

  void _initGenrand(int s) {
    _mt[0] = s & 0xffffffff;
    for (var i = 1; i < 624; i++) {
      final prev = _mt[i - 1];
      _mt[i] = (1812433253 * (prev ^ (prev >> 30)) + i) & 0xffffffff;
    }
    _mti = 624;
  }

  /// Python `random.seed(int)` → CPython `init_by_array` (least significant
  /// 32-bit word first). Tek kelimelik anahtar bile `init_genrand`'dan farklı
  /// bir durum üretir.
  void _initByArray(List<int> key) {
    _initGenrand(19650218);
    var i = 1;
    var j = 0;
    var k = math.max(624, key.length);
    while (k > 0) {
      final prev = _mt[i - 1];
      _mt[i] =
          ((_mt[i] ^ ((prev ^ (prev >> 30)) * 1664525)) + key[j] + j) &
          0xffffffff;
      i++;
      j++;
      if (i >= 624) {
        _mt[0] = _mt[623];
        i = 1;
      }
      if (j >= key.length) j = 0;
      k--;
    }
    for (k = 623; k > 0; k--) {
      final prev = _mt[i - 1];
      _mt[i] =
          ((_mt[i] ^ ((prev ^ (prev >> 30)) * 1566083941)) - i) & 0xffffffff;
      i++;
      if (i >= 624) {
        _mt[0] = _mt[623];
        i = 1;
      }
    }
    _mt[0] = 0x80000000;
  }

  int _int32() {
    if (_mti >= 624) {
      for (var kk = 0; kk < 624; kk++) {
        final y = (_mt[kk] & 0x80000000) | (_mt[(kk + 1) % 624] & 0x7fffffff);
        var next = _mt[(kk + 397) % 624] ^ (y >> 1);
        if (y & 1 != 0) next ^= 0x9908b0df;
        _mt[kk] = next & 0xffffffff;
      }
      _mti = 0;
    }
    var y = _mt[_mti++];
    y ^= y >> 11;
    y ^= (y << 7) & 0x9d2c5680;
    y ^= (y << 15) & 0xefc60000;
    y ^= y >> 18;
    return y & 0xffffffff;
  }

  double nextDouble() {
    final a = _int32() >> 5;
    final b = _int32() >> 6;
    return (a * 67108864.0 + b) * (1.0 / 9007199254740992.0);
  }

  int _getrandbits(int k) {
    if (k <= 32) return _int32() >> (32 - k);
    var result = 0;
    var bits = 0;
    while (bits < k) {
      result = (result << 32) | _int32();
      bits += 32;
    }
    return result & ((1 << k) - 1);
  }

  int _randBelow(int n) {
    if (n <= 0) throw ArgumentError.value(n, 'n');
    final k = n.bitLength;
    var r = _getrandbits(k);
    while (r >= n) {
      r = _getrandbits(k);
    }
    return r;
  }

  int choice(List<int> seq) => seq[_randBelow(seq.length)];

  double uniform(double a, double b) => a + (b - a) * nextDouble();
}

int _crc32(String input) {
  var crc = 0xffffffff;
  for (final unit in input.codeUnits) {
    crc ^= unit;
    for (var i = 0; i < 8; i++) {
      if (crc & 1 != 0) {
        crc = (crc >> 1) ^ 0xedb88320;
      } else {
        crc >>= 1;
      }
    }
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}

// ---------------------------------------------------------------------------
// Yüz geometrisi
// ---------------------------------------------------------------------------

class _FaceGeom {
  final int height;
  final List<List<double>> profile;
  const _FaceGeom(this.height, this.profile);
}

const Map<String, _FaceGeom> _faceGeom = {
  'oval': _FaceGeom(52, [
    [0, 16.0],
    [0.12, 20.0],
    [0.40, 22.0],
    [0.62, 20.8],
    [0.80, 16.4],
    [0.92, 11.6],
    [1.0, 6.8],
  ]),
  'square': _FaceGeom(50, [
    [0, 18.0],
    [0.12, 21.6],
    [0.40, 23.2],
    [0.72, 22.8],
    [0.90, 20.0],
    [1.0, 15.2],
  ]),
  'round': _FaceGeom(48, [
    [0, 14.0],
    [0.12, 20.8],
    [0.45, 24.0],
    [0.70, 22.0],
    [0.88, 17.2],
    [1.0, 10.0],
  ]),
  'heart': _FaceGeom(52, [
    [0, 16.8],
    [0.12, 22.4],
    [0.35, 23.6],
    [0.60, 18.8],
    [0.80, 12.8],
    [1.0, 5.2],
  ]),
  'oblong': _FaceGeom(58, [
    [0, 15.2],
    [0.10, 19.2],
    [0.50, 20.8],
    [0.80, 18.0],
    [1.0, 10.4],
  ]),
  'diamond': _FaceGeom(52, [
    [0, 12.0],
    [0.15, 17.6],
    [0.38, 23.6],
    [0.65, 18.8],
    [0.85, 12.0],
    [1.0, 5.2],
  ]),
  'triangle': _FaceGeom(52, [
    [0, 13.0],
    [0.12, 16.5],
    [0.40, 20.4],
    [0.70, 22.4],
    [0.90, 19.0],
    [1.0, 12.5],
  ]),
  'rectangle': _FaceGeom(58, [
    [0, 17.6],
    [0.12, 20.8],
    [0.45, 22.0],
    [0.80, 21.0],
    [0.93, 18.4],
    [1.0, 13.6],
  ]),
};

const Map<String, double> _fullness = {
  'slim': -0.08,
  'average': 0.0,
  'full': 0.09,
};

double _chinFactor(String chin, double u) {
  if (chin == 'pointed') return 1 - 0.30 * u;
  if (chin == 'round') return 1 + 0.16 * u;
  if (chin == 'square' || chin == 'cleft') return 1 + 0.28 * u;
  return 1.0;
}

class _EyeSpec {
  final double w;
  final double h;
  final double tilt;
  final double pUp;
  final double pLo;
  final int crease;
  final double socket;
  final double lid;
  final double browGap;
  const _EyeSpec(
    this.w,
    this.h,
    this.tilt,
    this.pUp,
    this.pLo,
    this.crease,
    this.socket,
    this.lid,
    this.browGap,
  );
}

const Map<String, _EyeSpec> _eyeSpecs = {
  'almond': _EyeSpec(12, 6.2, 1.2, 0.55, 0.9, 1, 0.0, 0.0, 4.6),
  'rounded': _EyeSpec(11, 8.2, 0.0, 0.45, 0.6, 1, 0.0, 0.0, 5.4),
  'monolid': _EyeSpec(12, 5.0, 0.8, 0.70, 0.9, 0, 0.0, 1.0, 4.6),
  'hooded': _EyeSpec(12, 5.4, 0.4, 0.60, 0.9, 2, 0.0, 1.6, 3.6),
  'deep_set': _EyeSpec(11, 5.6, 0.2, 0.60, 0.9, 1, 1.0, 0.0, 3.2),
  'upturned': _EyeSpec(12, 6.0, 2.6, 0.55, 0.9, 1, 0.0, 0.0, 4.8),
  'downturned': _EyeSpec(12, 6.0, -2.4, 0.55, 0.9, 1, 0.0, 0.0, 4.4),
  'narrow': _EyeSpec(11, 4.2, 0.6, 0.70, 0.9, 1, 0.0, 0.3, 4.4),
};

const Map<String, double> _eyeDx = {
  'close': 9.4,
  'average': 11.0,
  'wide': 13.0,
};

class _NoseSpec {
  final double length;
  final double wing;
  final double tip;
  final double nostril;
  final double bridge;
  final double bump;
  const _NoseSpec(
    this.length,
    this.wing,
    this.tip,
    this.nostril,
    this.bridge, [
    this.bump = 0.0,
  ]);
}

const Map<String, _NoseSpec> _noseSpecs = {
  'straight': _NoseSpec(18, 9.5, 3.2, 3.2, 4.5),
  'narrow': _NoseSpec(19, 7.5, 2.6, 2.6, 3.5),
  'broad': _NoseSpec(16, 13.0, 4.2, 4.2, 6.0),
  'button': _NoseSpec(13, 9.0, 3.6, 3.0, 4.0),
  'pointed': _NoseSpec(20, 8.0, 2.2, 2.8, 4.0),
  'aquiline': _NoseSpec(19, 9.5, 3.2, 3.2, 4.5, 1.0),
  'flat': _NoseSpec(14, 12.0, 3.8, 4.5, 6.5),
};

class _MouthSpec {
  final double w;
  final double tu;
  final double tl;
  final double smile;
  final double smirk;
  const _MouthSpec(this.w, this.tu, this.tl, this.smile, [this.smirk = 0.0]);
}

const Map<String, _MouthSpec> _mouthSpecs = {
  'neutral': _MouthSpec(15, 2.6, 3.6, 0.6),
  'thin': _MouthSpec(14, 1.8, 2.4, 0.2),
  'full': _MouthSpec(17, 3.6, 4.8, 0.5),
  'wide': _MouthSpec(21, 2.8, 3.6, 0.8),
  'small': _MouthSpec(11.5, 2.4, 3.2, 0.5),
  'smile': _MouthSpec(18, 2.6, 3.8, 2.6),
  'smirk': _MouthSpec(16, 2.6, 3.6, 0.3, 2.6),
};

class _EarSpec {
  final double rx;
  final double ry;
  final double out;
  const _EarSpec(this.rx, this.ry, this.out);
}

const Map<String, _EarSpec> _earSpecs = {
  'small': _EarSpec(3.0, 6.2, 0.0),
  'average': _EarSpec(3.8, 7.5, 0.0),
  'large': _EarSpec(4.6, 9.2, 0.6),
  'stickout': _EarSpec(4.0, 8.0, 2.8),
};

const Map<String, List<double>> _buildSpecs = {
  'slim': [7.2, 32.0],
  'average': [10.0, 40.0],
  'broad': [13.0, 48.0],
  'athletic': [15.6, 48.0],
};

class _FaceLayout {
  final String face;
  final String chin;
  final double fullness;
  final int top;
  final int h;
  final int bottom;
  final _EyeSpec eye;
  final int eyeY;
  final double eyeDx;
  final _NoseSpec nose;
  final int noseY;
  final _MouthSpec mouth;
  final int mouthY;
  final _EarSpec ear;
  final double neckHw;
  final double shoulderHw;

  const _FaceLayout({
    required this.face,
    required this.chin,
    required this.fullness,
    required this.top,
    required this.h,
    required this.bottom,
    required this.eye,
    required this.eyeY,
    required this.eyeDx,
    required this.nose,
    required this.noseY,
    required this.mouth,
    required this.mouthY,
    required this.ear,
    required this.neckHw,
    required this.shoulderHw,
  });

  double? hw(int y) {
    final g = _faceGeom[face] ?? _faceGeom['oval']!;
    final t = (y - top + 0.5) / g.height;
    if (t < 0 || t > 1) return null;
    var w = _interp(g.profile, t);
    if (t < 0.14) {
      w *=
          0.18 +
          0.82 *
              math.sqrt(
                math.max(0.0, 1 - math.pow((0.14 - t) / 0.14, 2).toDouble()),
              );
    }
    w *= 1 + fullness * (0.4 + 0.6 * t);
    if (t > 0.8) {
      w *= _chinFactor(chin, (t - 0.8) / 0.2);
    }
    return w;
  }
}

class FaceTraits {
  final String uid;
  final int age;
  final String skinTone;
  final String faceType;
  final String chinType;
  final String faceBuild;
  final String eyeShape;
  final String eyeSpacing;
  final String eyebrowType;
  final String noseType;
  final String mouthType;
  final String earType;
  final String hairStyle;
  final String hairColor;
  final String beardType;
  final String beardColor;
  final String bodyBuild;
  final String freckles;
  final String eyeColor;
  final String? mole;
  final String? scar;

  const FaceTraits({
    required this.uid,
    required this.age,
    required this.skinTone,
    required this.faceType,
    required this.chinType,
    required this.faceBuild,
    required this.eyeShape,
    required this.eyeSpacing,
    required this.eyebrowType,
    required this.noseType,
    required this.mouthType,
    required this.earType,
    required this.hairStyle,
    required this.hairColor,
    required this.beardType,
    required this.beardColor,
    required this.bodyBuild,
    required this.freckles,
    required this.eyeColor,
    this.mole,
    this.scar,
  });

  factory FaceTraits.fromPlayerFace(
    PlayerFace face, {
    required int age,
    required String uid,
  }) {
    return FaceTraits(
      uid: uid,
      age: age,
      skinTone: face.skinTone,
      faceType: face.faceType,
      chinType: face.chinType,
      faceBuild: face.faceBuild,
      eyeShape: face.eyeShape,
      eyeSpacing: face.eyeSpacing,
      eyebrowType: face.eyebrowType,
      noseType: face.noseType,
      mouthType: face.mouthType,
      earType: face.earType,
      hairStyle: face.hairStyle,
      hairColor: face.hairColor,
      beardType: face.beardType,
      beardColor: face.beardColor,
      bodyBuild: face.bodyBuild,
      freckles: face.freckles,
      eyeColor: face.eyeColor,
      mole: face.mole,
      scar: face.scar,
    );
  }
}

_FaceLayout _makeLayout(FaceTraits a) {
  final g = _faceGeom[a.faceType] ?? _faceGeom['oval']!;
  final eye = _eyeSpecs[a.eyeShape] ?? _eyeSpecs['almond']!;
  final nose = _noseSpecs[a.noseType] ?? _noseSpecs['straight']!;
  const top = _faceTop;
  final eyeY = top + _pyRound(0.43 * g.height);
  final build = _buildSpecs[a.bodyBuild] ?? _buildSpecs['average']!;
  return _FaceLayout(
    face: a.faceType,
    chin: a.chinType,
    fullness: _fullness[a.faceBuild] ?? 0.0,
    top: top,
    h: g.height,
    bottom: top + g.height - 1,
    eye: eye,
    eyeY: eyeY,
    eyeDx: _eyeDx[a.eyeSpacing] ?? _eyeDx['average']!,
    nose: nose,
    noseY: eyeY + _pyRound(0.15 * g.height + nose.length * 0.15),
    mouth: _mouthSpecs[a.mouthType] ?? _mouthSpecs['neutral']!,
    mouthY: top + _pyRound(0.80 * g.height),
    ear: _earSpecs[a.earType] ?? _earSpecs['average']!,
    neckHw: build[0],
    shoulderHw: build[1],
  );
}

// ---------------------------------------------------------------------------
// Gövde, kulak, yüz tabanı
// ---------------------------------------------------------------------------

void _drawBody(PixelCanvas canvas, _FaceLayout lay, String skin) {
  final ramp = _skinRamp(skin);
  final nhw = lay.neckHw;
  final shw = lay.shoulderHw;

  // Boyun (çene altı gölgesiyle)
  for (var y = lay.bottom - 12; y < faceGrid; y++) {
    final s = math.max(0.0, 1 - (y - (lay.bottom - 8)) / 16.0);
    for (var x = 0; x < faceGrid; x++) {
      final dx = x + 0.5 - _axis;
      if (dx.abs() > nhw) continue;
      final nx = dx / nhw;
      final nz = math.sqrt(math.max(0.05, 1 - nx * nx));
      final d = nx * _lx + nz * _lz;
      final lum = 0.5 + (d - 0.745) * 0.5 - 0.40 * s;
      canvas.set(x, y, _pick(ramp, lum, x, y));
    }
  }

  // Forma
  final sy = math.min(lay.bottom + 5, 84);
  final slope = (shw - nhw - 5) / 13.0;
  final jr = [_dark(_jerseyDark, 0.8), _jerseyDark, _jersey, _jerseyHi];
  final crx = nhw + 3.4;
  const cry = 8.0;
  final ccy = sy + 2.0;
  for (var y = sy; y < faceGrid; y++) {
    final k = y - sy;
    final hw = math.min(shw, nhw + 5 + k * slope);
    for (var x = 0; x < faceGrid; x++) {
      final dx = x + 0.5 - _axis;
      final adx = dx.abs();
      if (adx > hw) continue;
      final yc = y + 0.5;
      final eOut = math.pow(dx / crx, 2) + math.pow((yc - ccy) / cry, 2);
      final eIn =
          math.pow(dx / (crx - 3.0), 2) + math.pow((yc - ccy) / (cry - 3.0), 2);
      if (eOut <= 1.0 && yc < ccy) continue; // yakanın arka kısmı
      if (eIn <= 1.0) {
        canvas.set(x, y, _pick(ramp, 0.30 - 0.06 * (dx / nhw), x, y));
      } else if (eOut <= 1.0) {
        canvas.set(
          x,
          y,
          _pick(
            [_dark(_collar, 0.78), _dark(_collar, 0.9), _collar],
            0.75 - 0.35 * (dx / crx),
            x,
            y,
          ),
        );
      } else if (k >= 4 && hw - 9 <= adx && adx <= hw - 6.5) {
        canvas.set(
          x,
          y,
          (dx < 0 || (x + y) % 2 == 0) ? _collar : _dark(_collar, 0.85),
        );
      } else {
        canvas.set(x, y, _pick(jr, 0.66 - 0.42 * (dx / shw), x, y));
      }
    }
  }
}

void _drawEars(PixelCanvas canvas, _FaceLayout lay, String skin) {
  final ramp = _skinRamp(skin);
  final sp = lay.ear;
  final ycen = lay.eyeY + 6;
  final w = lay.hw(ycen) ?? 20.0;
  for (final side in [-1, 1]) {
    final cx = _axis + side * (w + sp.rx * 0.35 + sp.out);
    for (final p in _ellipsePixels(cx, ycen.toDouble(), sp.rx, sp.ry)) {
      var lum = _sphereLum(p.nx * 0.6, p.ny * 0.6) - (side > 0 ? 0.16 : 0.0);
      final inner =
          math.pow((p.nx + side * 0.30) / 0.45, 2) + math.pow(p.ny / 0.62, 2);
      if (inner <= 1.0) lum -= 0.28;
      canvas.set(p.x, p.y, _pick(ramp, lum, p.x, p.y));
    }
  }
}

void _drawFaceBase(PixelCanvas canvas, _FaceLayout lay, String skin) {
  final ramp = _skinRamp(skin);
  for (var y = lay.top; y <= lay.bottom; y++) {
    final w = lay.hw(y);
    if (w == null) continue;
    final t = (y - lay.top + 0.5) / lay.h;
    for (var x = 0; x < faceGrid; x++) {
      final dx = x + 0.5 - _axis;
      if (dx.abs() > w) continue;
      final nx = math.max(-1.0, math.min(1.0, dx / w));
      final ny = (t - 0.40) * 1.1;
      final nz = math.sqrt(math.max(0.06, 1 - 0.9 * nx * nx));
      final nl = math.sqrt(math.pow(0.95 * nx, 2) + ny * ny + nz * nz);
      final d = (0.95 * nx * _lx + ny * _ly + nz * _lz) / nl;
      var lum = 0.5 + (d - 0.745) * 0.5;
      lum +=
          0.20 *
          math.exp(
            -(math.pow((nx + 0.15) / 0.45, 2) + math.pow((t - 0.14) / 0.10, 2)),
          ); // alın
      lum +=
          0.12 *
          math.exp(
            -(math.pow((nx + 0.55) / 0.25, 2) + math.pow((t - 0.50) / 0.10, 2)),
          ); // elmacık
      canvas.set(x, y, _pick(ramp, lum, x, y));
    }
  }

  if (lay.chin == 'cleft') {
    // çene çukuru
    final p = _skinPalette[skin] ?? _skinPalette['medium_tan']!;
    for (var y = lay.bottom - 7; y < lay.bottom - 1; y++) {
      canvas.set(47, y, _alpha(p.shade, 150));
      canvas.set(48, y, _alpha(_dark(p.shade, 0.8), 120));
    }
  }
}

// ---------------------------------------------------------------------------
// Yaş çizgileri, çil, allık
// ---------------------------------------------------------------------------

void _drawAgeLines(
  PixelCanvas canvas,
  _FaceLayout lay,
  String skin,
  int level,
) {
  if (level == 0) return;
  final p = _skinPalette[skin] ?? _skinPalette['medium_tan']!;
  final col = _alpha(_dark(p.shade, 0.82), level == 1 ? 70 : 105);
  final top = lay.top;
  final ys = level == 1 ? [top + 11] : [top + 9, top + 12];
  for (final yb in ys) {
    for (var x = 36; x < 60; x++) {
      final dx = (x + 0.5 - _axis).abs();
      if (dx <= 11) {
        canvas.set(x, (yb + 0.012 * dx * dx).toInt(), col);
      }
    }
  }
  for (final side in [-1, 1]) {
    final xo = _axis + side * (lay.eyeDx + 6);
    for (final e in [
      [-1.0, 6.0, -3.0],
      [1.0, 6.5, 1.2],
      [3.0, 6.0, 5.0],
    ]) {
      canvas.line(
        xo + side * 1.5,
        (lay.eyeY + e[0]).toDouble(),
        xo + side * e[1],
        lay.eyeY + e[2],
        col,
      );
    }
  }
  if (level == 2) {
    for (final side in [-1, 1]) {
      final x0 = _axis + side * (lay.nose.wing / 2 + 2);
      final y0 = (lay.noseY + 1).toDouble();
      final x1 = _axis + side * (lay.mouth.w / 2 + 3);
      final y1 = (lay.mouthY - 1).toDouble();
      for (var i = 0; i < 25; i++) {
        final t = i / 24;
        canvas.set(
          (x0 + (x1 - x0) * t + side * 3 * math.sin(math.pi * t)).toInt(),
          (y0 + (y1 - y0) * t).toInt(),
          col,
        );
      }
      final cx = _axis + side * lay.eyeDx;
      for (var x = (cx - 5).toInt(); x < (cx + 5).toInt(); x++) {
        canvas.set(
          x,
          (lay.eyeY + 7.5 + 0.06 * math.pow(x - cx, 2) * 0.3).toInt(),
          _alpha(col, 70),
        );
      }
    }
  }
}

void _drawBlush(PixelCanvas canvas, _FaceLayout lay) {
  final cy = lay.noseY + 1;
  for (final p in _ellipsePixels(_axis - 16, cy.toDouble(), 5.6, 3.2)) {
    canvas.sym(p.x, p.y, const Rgba(214, 96, 96, 40));
  }
}

void _drawFreckles(
  PixelCanvas canvas,
  _FaceLayout lay,
  String skin,
  String level,
  String uid,
) {
  if (level == 'none' || level.isEmpty) return;
  final p = _skinPalette[skin] ?? _skinPalette['medium_tan']!;
  final col = _mix(p.main, const Rgba(120, 70, 36, 255), 0.55);
  final rng = _PyRandom(_crc32('$uid:freckle_pos'));
  final n = level == 'light' ? 26 : 62;
  for (var i = 0; i < n; i++) {
    final side = rng.choice(const [-1, 1]);
    double x;
    double y;
    if (rng.nextDouble() < 0.30) {
      x = _axis + rng.uniform(-5.5, 5.5);
      y = lay.noseY + rng.uniform(-9, 0);
    } else {
      x = _axis + side * rng.uniform(6, 20);
      y = lay.noseY + rng.uniform(-6, 5);
    }
    canvas.set(
      x.toInt(),
      y.toInt(),
      _alpha(col, rng.choice(const [120, 160, 200])),
    );
  }
}

// ---------------------------------------------------------------------------
// Burun, ağız
// ---------------------------------------------------------------------------

void _drawNose(PixelCanvas canvas, _FaceLayout lay, String skin) {
  final pal = _skinPalette[skin] ?? _skinPalette['medium_tan']!;
  final ramp = _skinRamp(skin);
  final sp = lay.nose;
  final ny = lay.noseY;
  final dark = _mix(pal.shade, pal.outline, 0.5);
  final topY = lay.eyeY + 4;
  final bw = sp.bridge / 2;

  for (var y = topY; y < ny - 3; y++) {
    final t = (y - topY) / math.max(1, (ny - 3 - topY));
    final w = bw * (0.7 + 0.3 * t);
    final xl = _pyRound(_axis - w);
    final xr = _pyRound(_axis + w) - 1;
    canvas.set(xl, y, _alpha(pal.hi, 110));
    canvas.set(xl + 1, y, _alpha(pal.hi, 60));
    canvas.set(xr, y, _alpha(pal.shade, 150));
    canvas.set(xr - 1, y, _alpha(pal.shade, 80));
  }

  if (sp.bump != 0) {
    final by = topY + ((ny - topY) * 0.35).toInt();
    for (final p in _ellipsePixels(_axis - 0.5, by.toDouble(), 3.0, 2.4)) {
      canvas.set(p.x, p.y, _alpha(pal.hi, 110));
    }
    for (var x = (_axis + 1).toInt(); x < (_axis + bw + 2).toInt(); x++) {
      canvas.set(x, by + 3, _alpha(pal.shade, 150));
    }
  }

  for (final side in [-1, 1]) {
    for (final p in _ellipsePixels(
      _axis + side * sp.wing / 2,
      ny - 0.5,
      3.2,
      3.0,
    )) {
      canvas.set(
        p.x,
        p.y,
        _pick(
          ramp,
          _sphereLum(p.nx, p.ny) + (side < 0 ? 0.05 : -0.05),
          p.x,
          p.y,
        ),
      );
    }
  }
  for (final p in _ellipsePixels(_axis, ny - 1.8, sp.tip + 1.2, sp.tip)) {
    canvas.set(p.x, p.y, _pick(ramp, _sphereLum(p.nx, p.ny) + 0.06, p.x, p.y));
  }
  for (final side in [-1, 1]) {
    for (final p in _ellipsePixels(
      _axis + side * sp.nostril,
      ny + 1.6,
      1.7,
      1.1,
    )) {
      canvas.set(p.x, p.y, dark);
    }
  }
  for (
    var x = (_axis - sp.wing / 2).toInt() - 1;
    x <= (_axis + sp.wing / 2).toInt() + 1;
    x++
  ) {
    if ((x + 0.5 - _axis).abs() <= sp.wing / 2 + 0.5) {
      canvas.set(x, ny + 3, _alpha(pal.shade, 120));
      canvas.set(x, ny + 4, _alpha(pal.shade, 60));
    }
  }
}

void _drawMouth(PixelCanvas canvas, _FaceLayout lay, String skin) {
  final pal = _skinPalette[skin] ?? _skinPalette['medium_tan']!;
  final sp = lay.mouth;
  final lip = _mix(pal.main, const Rgba(176, 70, 76, 255), 0.55);
  final lipUp = _dark(lip, 0.78);
  final lipHi = _mix(lip, const Rgba(255, 210, 210, 255), 0.30);
  final line = _dark(lip, 0.42);
  final my = lay.mouthY;
  final half = sp.w / 2;
  for (
    var x = (_axis - half).toInt() - 1;
    x <= (_axis + half).toInt() + 1;
    x++
  ) {
    final s = (x + 0.5 - _axis) / half;
    if (s.abs() > 1) continue;
    final ym =
        my -
        sp.smile * s * s -
        sp.smirk * math.pow(math.max(0.0, s), 2) +
        sp.smirk * 0.4 * math.pow(math.max(0.0, -s), 2);
    final top =
        ym -
        sp.tu *
            math.pow(1 - s * s, 0.7) *
            (0.72 + 0.28 * math.min(1.0, s.abs() * 3.5));
    final bot = ym + sp.tl * math.pow(1 - s * s, 0.8);
    for (var y = (top).toInt() - 1; y <= (bot).toInt() + 3; y++) {
      final yc = y + 0.5;
      if (top <= yc && yc < ym - 0.55) {
        canvas.set(x, y, lipUp);
      } else if ((yc - ym).abs() <= 0.55) {
        canvas.set(x, y, line);
      } else if (ym < yc && yc <= bot) {
        canvas.set(
          x,
          y,
          (s.abs() < 0.4 && yc <= ym + 0.55 * sp.tl) ? lipHi : lip,
        );
      } else if (bot < yc && yc <= bot + 2.4 && s.abs() < 0.55) {
        canvas.set(x, y, _alpha(pal.shade, 110));
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Sakal
// ---------------------------------------------------------------------------

(bool, bool) _inMustache(int y, double adx, int my, bool handlebar) {
  final yc = y + 0.5;
  double center;
  double half;
  if (handlebar) {
    if (adx > 14.5) return (false, false);
    center = adx <= 9
        ? my - 4.6 + 0.12 * adx
        : my - 4.6 + 0.12 * 9 - (adx - 9) * 1.1;
    half = adx <= 9 ? 2.8 - 0.12 * adx : 2.0;
  } else {
    if (adx > 11) return (false, false);
    center = my - 4.6 + 0.12 * adx;
    half = math.max(1.2, 2.8 - 0.12 * adx);
  }
  return ((yc - center).abs() <= half, yc > center + 0.4);
}

void _drawBeard(
  PixelCanvas canvas,
  _FaceLayout lay,
  String beard,
  String color,
) {
  if (beard == 'none' || beard.isEmpty) return;
  final pal = _beardPalette[color] ?? _beardPalette['black']!;
  final bMain = pal.main;
  final bDark = pal.dark;
  final bHi = _mix(bMain, const Rgba(255, 255, 255, 255), 0.18);
  final my = lay.mouthY;
  final ey = lay.eyeY;
  final bottom = lay.bottom;
  final tu = lay.mouth.tu;
  final tl = lay.mouth.tl;
  final mw = lay.mouth.w;
  final longB = beard == 'long_beard';
  final pad =
      (beard == 'full_beard' || beard == 'chinstrap' || beard == 'long_beard')
      ? 1.0
      : 0.0;
  final ext = longB ? 0.06 : 0.15;
  final yEnd = bottom + (longB ? 20 : 8);
  final holeCy = my + (tl - tu) * 0.5;
  final hx = mw / 2 + 2.2;
  final hy = math.max(tu, tl) + 2.0;

  double? hwAt(int y) {
    final w = lay.hw(y);
    if (w != null) return w + pad;
    if (y > bottom) {
      final last = lay.hw(bottom) ?? 6.0;
      final w2 = last * (1 - (y - bottom) * ext) + pad;
      return w2 > 1.0 ? w2 : null;
    }
    return null;
  }

  for (var y = ey - 8; y <= yEnd; y++) {
    final w = hwAt(y);
    if (w == null) continue;
    for (var x = 0; x < faceGrid; x++) {
      final dx = x + 0.5 - _axis;
      final adx = dx.abs();
      if (adx > w) continue;
      final edge = w - adx;
      var hit = false;
      var tone = bMain;
      var a = 255;

      if (beard == 'stubble') {
        final nearMouth = adx <= mw / 2 + 1 && my - 3 <= y && y <= my + tl + 3;
        if (ey + 10 <= y && y <= bottom && (x + y) % 2 == 0 && !nearMouth) {
          hit = true;
          tone = bDark;
          a = (edge < 6 || y >= bottom - 6) ? 120 : 70;
        }
      } else if (beard == 'full_beard' || beard == 'long_beard') {
        final hole =
            math.pow(adx / hx, 2) + math.pow((y + 0.5 - holeCy) / hy, 2) <= 1.0;
        if (!hole && (y >= ey + 14 || (y >= ey - 2 && edge <= 4.8))) {
          hit = true;
        }
      } else if (beard == 'goatee') {
        final gw = math.max(3.2, 7.0 - (y - (my + tl + 2)) * 0.45);
        if (my + tl + 2 <= y && y <= bottom + 2 && adx <= gw) {
          hit = true;
        }
      } else if (beard == 'mustache' ||
          beard == 'handlebar' ||
          beard == 'anchor' ||
          beard == 'van_dyke') {
        final m = _inMustache(y, adx, my, beard == 'handlebar');
        if (m.$1) {
          hit = true;
          tone = m.$2 ? bDark : bMain;
        } else if (beard == 'anchor') {
          if (my - 1 <= y && y <= my + tl + 4 && 7.2 <= adx && adx <= 9.6) {
            hit = true;
          } else if (my + tl + 6 <= y && y <= bottom + 2 && adx <= 3.6) {
            hit = true;
          }
        } else if (beard == 'van_dyke') {
          final gw = math.max(2.6, 5.4 - (y - (my + tl + 4)) * 0.4);
          if (my + tl + 4 <= y && y <= bottom + 2 && adx <= gw) {
            hit = true;
          }
        }
      } else if (beard == 'chinstrap') {
        if (ey + 6 <= y &&
            y <= bottom + 2 &&
            (edge <= 4.0 || y >= bottom - 3)) {
          hit = true;
        }
      } else if (beard == 'soul_patch') {
        if (my + tl + 2 <= y && y <= my + tl + 9 && adx <= 2.6) {
          hit = true;
        }
      } else if (beard == 'mutton_chops') {
        if (ey - 8 <= y && y <= my + 4 && edge <= 6.0 + (y - ey) * 0.15) {
          hit = true;
        }
      } else if (beard == 'sideburns') {
        if (ey - 8 <= y && y <= ey + 12 && edge <= 3.6) {
          hit = true;
        }
      }

      if (!hit) continue;
      if (identical(tone, bMain) && a == 255) {
        final n = (x * 5 + y * 11) % 7;
        if (edge < 2.6 || y > bottom) {
          tone = bDark;
        } else if (n == 0) {
          tone = bDark;
        } else if (n == 1 && dx < 0) {
          tone = bHi;
        }
      }
      canvas.set(x, y, a == 255 ? tone : _alpha(tone, a));
    }
  }
}

// ---------------------------------------------------------------------------
// Göz ve kaş
// ---------------------------------------------------------------------------

void _drawEye(
  PixelCanvas canvas,
  double cx,
  double cy,
  _EyeSpec sp,
  bool mirror,
  String skin,
  Rgba irisCol,
  int ageLevel,
) {
  final pal = _skinPalette[skin] ?? _skinPalette['medium_tan']!;
  final half = sp.w / 2;
  final lash = _mix(pal.outline, const Rgba(0, 0, 0, 255), 0.2);
  final creaseCol = _dark(pal.shade, 0.78);
  final lowerCol = _alpha(_mix(pal.shade, pal.outline, 0.4), 190);
  final irisD = _dark(irisCol, 0.55);
  final irisL = _mix(irisCol, const Rgba(255, 255, 255, 255), 0.22);
  const pupil = Rgba(14, 12, 14, 255);
  final ri = math.min(sp.h * 0.5 + 0.9, 5.0);
  final pr = ri * 0.45;
  final icy = cy + 0.6;
  final hl = (cx - ri * 0.38, icy - ri * 0.42);

  for (var x = (cx - half).toInt() - 3; x < (cx + half).toInt() + 4; x++) {
    final xc = x + 0.5;
    var s = (xc - cx) / half;
    if (mirror) s = -s;
    if (s.abs() > 1.0) continue;
    final e = 1 - s * s;
    final shift = sp.tilt * s * 0.5;
    final yu =
        cy +
        shift -
        sp.h * 0.55 * math.pow(e, sp.pUp) +
        sp.lid * 0.9 * math.pow(e, 0.5);
    final yl = cy + shift + sp.h * 0.45 * math.pow(e, sp.pLo);

    if (sp.socket > 0) {
      for (var y = (yu - 7).toInt(); y < yu.toInt(); y++) {
        canvas.set(
          x,
          y,
          _alpha(_dark(pal.shade, 0.7), (60 * sp.socket).toInt()),
        );
      }
    }

    for (var y = yu.toInt() - 1; y <= yl.toInt() + 1; y++) {
      final yc = y + 0.5;
      if (!(yu <= yc && yc <= yl)) continue;
      final dist = math.sqrt(math.pow(xc - cx, 2) + math.pow(yc - icy, 2));
      Rgba col;
      if (dist <= ri) {
        if (dist <= pr) {
          col = pupil;
        } else {
          final t = (yc - (icy - ri)) / (2 * ri);
          col = _mix(irisD, irisL, math.max(0.0, math.min(1.0, t)));
          if (dist > ri - 1.0) col = _dark(col, 0.7);
        }
        if (math.sqrt(math.pow(xc - hl.$1, 2) + math.pow(yc - hl.$2, 2)) <=
            1.15) {
          col = const Rgba(255, 255, 255, 255);
        }
      } else {
        col = _whiteEye;
        final sh = math.max(0.0, 1 - (yc - yu) / 2.6);
        col = _mix(col, const Rgba(170, 150, 160, 255), 0.45 * sh);
        if (s > 0.78) {
          col = _mix(col, const Rgba(226, 160, 160, 255), 0.5);
        }
      }
      canvas.set(x, y, col);
    }

    final lt = 1.3 + (s < -0.5 ? 1.0 : 0.0);
    for (var y = yu.toInt() - 2; y <= (yu + lt).toInt() + 1; y++) {
      if (yu - 0.4 <= y + 0.5 && y + 0.5 <= yu + lt) {
        canvas.set(x, y, lash);
      }
    }
    for (var y = yl.toInt() - 1; y <= yl.toInt() + 1; y++) {
      if (yl - 0.2 <= y + 0.5 && y + 0.5 <= yl + 0.8) {
        canvas.set(x, y, lowerCol);
      }
    }

    if (sp.crease == 1 && -0.95 < s && s < 0.9) {
      final ylC = yu - 2.7 - 0.8 * math.pow(e, 0.5);
      for (var y = (ylC).toInt() - 1; y <= (ylC).toInt() + 1; y++) {
        if ((y + 0.5 - ylC).abs() <= 0.55) {
          canvas.set(x, y, _alpha(creaseCol, 200));
        }
      }
    } else if (sp.crease == 2) {
      for (var y = yu.toInt() - 6; y < yu.toInt(); y++) {
        if (yu - 4.2 <= y + 0.5 && y + 0.5 <= yu - 0.4) {
          canvas.set(x, y, _alpha(creaseCol, 105));
        } else if ((y + 0.5 - (yu - 4.6)).abs() <= 0.5) {
          canvas.set(x, y, _alpha(creaseCol, 190));
        }
      }
    } else if (sp.crease == 0 && sp.lid > 0) {
      for (var y = yu.toInt() - 5; y < yu.toInt(); y++) {
        if (yu - 3.2 <= y + 0.5 && y + 0.5 <= yu - 0.4) {
          canvas.set(x, y, _alpha(pal.hi, 70));
        }
      }
    }
    if (ageLevel == 2 && s.abs() < 0.8) {
      canvas.set(x, (yl + 2.5).toInt(), _alpha(creaseCol, 70));
    }
  }
}

void _drawEyes(
  PixelCanvas canvas,
  _FaceLayout lay,
  String skin,
  String eyeColor,
  int ageLevel,
) {
  final iris = _eyeColors[eyeColor] ?? _eyeColors['dark']!;
  for (final side in [-1, 1]) {
    _drawEye(
      canvas,
      _axis + side * lay.eyeDx,
      lay.eyeY.toDouble(),
      lay.eye,
      side > 0,
      skin,
      iris,
      ageLevel,
    );
  }
}

class _BrowSpec {
  final double length;
  final double thick;
  final double arch;
  final double peak;
  final double tilt;
  final bool hairy;
  const _BrowSpec(
    this.length,
    this.thick,
    this.arch,
    this.peak,
    this.tilt, [
    this.hairy = false,
  ]);
}

const Map<String, _BrowSpec> _browSpecs = {
  'straight': _BrowSpec(15, 2.6, 0.0, 0.5, 0.0),
  'curved': _BrowSpec(15, 2.8, 2.2, 0.45, 0.5),
  'thick': _BrowSpec(16, 4.6, 1.2, 0.5, 0.5),
  'arched': _BrowSpec(15, 2.6, 3.8, 0.62, 1.0),
  'bushy': _BrowSpec(16, 5.2, 1.0, 0.5, 0.3, true),
  'thin': _BrowSpec(15, 1.6, 1.6, 0.55, 0.5),
  'angled': _BrowSpec(15, 3.0, 2.0, 0.7, 3.2),
};

double _browY(_FaceLayout lay) {
  return lay.eyeY - lay.eye.h * 0.55 - lay.eye.browGap;
}

void _drawEyebrows(
  PixelCanvas canvas,
  _FaceLayout lay,
  String brow,
  String hairColor,
) {
  final hp = _hairPalette[hairColor] ?? _hairPalette['black']!;
  final sp = _browSpecs[brow] ?? _browSpecs['straight']!;
  final main = _dark(hp.main, 0.82);
  final dark = _dark(hp.dark, 0.9);
  final by = _browY(lay);
  final ox = _axis - lay.eyeDx - 9.5;
  for (var x = (ox).toInt() - 1; x <= (ox + sp.length).toInt() + 1; x++) {
    final s = (x + 0.5 - ox) / sp.length;
    if (s < 0 || s > 1) continue;
    final bump = math.max(0.0, 1 - math.pow((s - sp.peak) / 0.55, 2));
    final yc = by - sp.arch * bump + sp.tilt * (s - 0.5);
    final th =
        sp.thick *
        (0.30 + 0.70 * math.min(1.0, s / 0.55)) *
        (s < 0.92 ? 1.0 : math.max(0.4, 1 - (s - 0.92) * 6));
    for (var y = (yc - th).toInt() - 1; y <= (yc + th).toInt() + 1; y++) {
      final d = (y + 0.5 - yc).abs();
      if (d > th / 2) continue;
      var tone = (y + 0.5 - yc) > th * 0.15 ? dark : main;
      if (sp.hairy) {
        if (d > th / 2 - 0.8 && (x + y) % 5 == 0) continue;
        if ((x * 5 + y * 3) % 7 == 0) {
          tone = identical(tone, main) ? dark : main;
        }
      }
      canvas.sym(x, y, tone);
    }
  }
}

// ---------------------------------------------------------------------------
// Saç
// ---------------------------------------------------------------------------

class _HairSpec {
  final double volume;
  final double extra;
  final double longEnd;
  final double sideCut;
  final double sideburnEnd;
  final double hairline;
  final double temple;
  final double part;
  final String texture;
  final double flare;
  final double? fadeStart;
  final bool back;
  final double mohawkW;
  final bool baldInner;
  final bool bun;
  final double dome;
  const _HairSpec(
    this.volume,
    this.extra,
    this.longEnd,
    this.sideCut,
    this.sideburnEnd,
    this.hairline,
    this.temple,
    this.part,
    this.texture, {
    this.flare = 0.0,
    this.fadeStart,
    this.back = false,
    this.mohawkW = 0.0,
    this.baldInner = false,
    this.bun = false,
    this.dome = 1.0,
  });
}

const Map<String, _HairSpec> _hairSpecs = {
  'buzz_cut': _HairSpec(5, 0.4, 14, 4.0, 12, 5.2, 2.4, 0.0, 'buzz'),
  'short_crop': _HairSpec(8, 1.4, 18, 4.0, 16, 7.2, 2.0, 0.3, 'straight'),
  'slicked_back': _HairSpec(10, 1.0, 18, 3.4, 14, 2.6, 4.5, 0.0, 'slick'),
  'side_part': _HairSpec(9.5, 1.6, 20, 4.0, 16, 6.0, 2.5, 1.3, 'straight'),
  'quiff': _HairSpec(17, 1.6, 18, 4.0, 16, 8.6, 2.0, -0.6, 'slick', dome: 0.85),
  'curly_fade': _HairSpec(
    12,
    2.0,
    22,
    3.2,
    12,
    8.8,
    1.2,
    0.0,
    'curly',
    fadeStart: 12.0,
  ),
  'afro': _HairSpec(20, 8.0, 30, 3.0, 22, 9.0, 1.0, 0.0, 'curly'),
  'wavy_medium': _HairSpec(
    10,
    2.8,
    42,
    4.4,
    36,
    7.2,
    3.0,
    0.55,
    'wavy',
    flare: 0.07,
    back: true,
  ),
  'long_straight': _HairSpec(
    9,
    2.4,
    50,
    3.6,
    40,
    7.0,
    2.0,
    0.4,
    'straight',
    flare: 0.05,
    back: true,
  ),
  'long_bun': _HairSpec(
    7,
    1.2,
    16,
    3.6,
    12,
    6.0,
    2.0,
    0.2,
    'straight',
    bun: true,
  ),
  'mohawk': _HairSpec(
    13,
    0.0,
    16,
    4.0,
    12,
    7.0,
    0.0,
    0.0,
    'slick',
    mohawkW: 8.0,
  ),
  'undercut': _HairSpec(
    15,
    0.6,
    22,
    3.0,
    12,
    8.5,
    2.0,
    0.6,
    'slick',
    fadeStart: 5.0,
    dome: 0.82,
  ),
  'dreadlocks': _HairSpec(
    10,
    3.0,
    52,
    4.4,
    40,
    8.0,
    2.5,
    0.2,
    'locs',
    back: true,
  ),
  'cornrows': _HairSpec(6.5, 1.0, 16, 3.6, 12, 7.0, 1.5, 0.0, 'rows'),
  'balding': _HairSpec(
    6,
    1.4,
    22,
    3.6,
    18,
    9.0,
    2.0,
    0.0,
    'straight',
    baldInner: true,
  ),
};

double? _hairHw(_FaceLayout lay, _HairSpec spec, int y, bool back) {
  final extra = spec.extra + (back ? 2.8 : 0.0);
  final longEnd = spec.longEnd + (back ? 12 : 0);
  final c = y - lay.top + 0.5;
  final ref = lay.hw(lay.top + 8) ?? 18.0;
  final hwTop = spec.mohawkW != 0 ? spec.mohawkW : ref + extra;

  if (c < 0) {
    final u = -c / spec.volume;
    if (u > 1) return null;
    if (spec.mohawkW != 0) {
      return hwTop * math.sqrt(math.max(0.0, 1 - math.pow(u, 6)));
    }
    return hwTop * spec.dome * math.sqrt(1 - u * u);
  }
  if (c > longEnd) return null;
  if (spec.mohawkW != 0) return hwTop;
  if (c < 9) {
    return hwTop * (spec.dome + (1 - spec.dome) * (c / 9));
  }

  final base = lay.hw(math.min(y, lay.bottom - 12)) ?? 16.0;
  var hw = base + extra + spec.flare * (c - 9);
  if (back && c > 40) {
    hw *= math.max(0.0, 1 - (c - 40) / 16);
  }
  final r = longEnd - c;
  if (!back && r < 12) {
    hw *= 0.55 + 0.45 * (r / 12);
  }
  return hw > 1.0 ? hw : null;
}

bool _foreheadCut(_FaceLayout lay, _HairSpec spec, int x, int y) {
  final fh = lay.hw(y);
  if (fh == null) return false;
  final dx = x + 0.5 - _axis;
  final c = y - lay.top + 0.5;
  final hl =
      spec.hairline +
      spec.part * dx * 0.35 +
      spec.temple * math.pow(dx.abs() / 20, 2);
  if (c < hl) return false;
  final sc = c <= spec.sideburnEnd ? spec.sideCut : 0.0;
  return dx.abs() <= fh - sc;
}

int _hairIdx(String tex, int x, int y, double dx, double c) {
  if (tex == 'straight') {
    final k = (x * 3 + y ~/ 2) % 7;
    return k == 0 ? 1 : (k == 3 && dx < 10 ? 3 : 2);
  }
  if (tex == 'slick') {
    final k = (x * 2 - (c * 0.8).toInt()) % 6;
    return k == 0 ? 1 : (k == 2 && dx < 12 ? 3 : 2);
  }
  if (tex == 'buzz') {
    return (x + y) % 2 == 0 ? 1 : 2;
  }
  if (tex == 'curly') {
    final off = (y ~/ 5) % 2 != 0 ? 2.5 : 0.0;
    final fx = (x + off) % 5 - 2.0;
    final fy = (y % 5) - 2.0;
    final d = math.sqrt(fx * fx + fy * fy);
    if (d > 2.3) return 0;
    if (fx < 0.5 && fy < 0.5 && d < 2.0 && dx < 14) return 3;
    return (d > 1.7 || (fx > 0.5 && fy > 0.5)) ? 1 : 2;
  }
  if (tex == 'wavy') {
    final w = (x + (2.6 * math.sin(y * 0.45)).round()) % 6;
    return w == 0 ? 1 : ((w == 1 || w == 2) && dx < 6 ? 3 : 2);
  }
  if (tex == 'locs') {
    final g = x % 6;
    final seg = (y ~/ 4) % 3;
    return g == 5 ? 0 : (g == 1 && dx < 8 ? 3 : (seg == 0 && g == 3 ? 1 : 2));
  }
  if (tex == 'rows') {
    final g = x % 5;
    return g == 0 ? 0 : (g == 2 ? 3 : 2);
  }
  return 2;
}

int _encode(int x, int y) => y * faceGrid + x;

void _drawHair(
  PixelCanvas canvas,
  _FaceLayout lay,
  String style,
  String color,
  String skin, {
  bool back = false,
}) {
  final spec = _hairSpecs[style];
  if (spec == null || (back && !spec.back)) return;
  final hp = _hairPalette[color] ?? _hairPalette['black']!;
  final ramp = [_dark(hp.dark, 0.82), hp.dark, hp.main, hp.hi];

  final mask = <int>{};
  final scalp = <int>{};
  final inner = (lay.hw(lay.top + 8) ?? 18.0) + spec.extra - 9;
  final y0 = math.max(0, lay.top - spec.volume.ceil() - 1);
  final y1 = math.min(
    faceGrid - 1,
    lay.top + (spec.longEnd + (back ? 12 : 0)).toInt() + 1,
  );
  for (var y = y0; y <= y1; y++) {
    final hw = _hairHw(lay, spec, y, back);
    if (hw == null) continue;
    final c = y - lay.top + 0.5;
    for (var x = 0; x < faceGrid; x++) {
      final adx = (x + 0.5 - _axis).abs();
      if (adx > hw) continue;
      if (!back) {
        if (_foreheadCut(lay, spec, x, y)) continue;
        if (spec.baldInner && c < 14 && adx < inner) {
          scalp.add(_encode(x, y));
          continue;
        }
      }
      mask.add(_encode(x, y));
    }
  }

  if (spec.texture == 'curly' && !back) {
    final snapshot = Set<int>.of(mask);
    mask.removeWhere((key) {
      final x = key % faceGrid;
      final y = key ~/ faceGrid;
      if (snapshot.contains(_encode(x, y - 1))) return false;
      return (((x >> 1) * 7 + 3) % 5 == 0) && y < lay.top;
    });
  }

  if (scalp.isNotEmpty) {
    final sramp = _skinRamp(skin);
    for (final key in scalp) {
      final x = key % faceGrid;
      final y = key ~/ faceGrid;
      final fh = lay.hw(y);
      final dx = x + 0.5 - _axis;
      if (fh == null || dx.abs() > fh) continue;
      canvas.set(x, y, _pick(sramp, 0.62 - 0.45 * (dx / 22), x, y));
    }
  }

  if (spec.mohawkW != 0) {
    for (var y = lay.top; y < lay.top + 16; y++) {
      final fh = lay.hw(y);
      if (fh == null) continue;
      for (var x = 0; x < faceGrid; x++) {
        final adx = (x + 0.5 - _axis).abs();
        if (spec.mohawkW < adx && adx <= fh * 0.98 && (x + y) % 2 == 0) {
          canvas.set(x, y, _alpha(hp.dark, 60));
        }
      }
    }
  }

  final ordered = mask.toList()..sort();
  for (final key in ordered) {
    final x = key % faceGrid;
    final y = key ~/ faceGrid;
    final dx = x + 0.5 - _axis;
    final c = y - lay.top + 0.5;

    if (back) {
      canvas.set(x, y, (x + y) % 3 != 0 ? hp.dark : _dark(hp.dark, 0.8));
      continue;
    }

    if (spec.fadeStart != null && c > spec.fadeStart!) {
      if (c < spec.fadeStart! + 4.4) {
        if ((x + y) % 2 == 0) canvas.set(x, y, _alpha(hp.dark, 170));
      } else if (c < spec.fadeStart! + 9 && (x + y) % 4 == 0) {
        canvas.set(x, y, _alpha(hp.dark, 110));
      }
      continue;
    }

    var idx = _hairIdx(spec.texture, x, y, dx, c);
    final topEdge = !mask.contains(_encode(x, y - 1));
    final botEdge = !mask.contains(_encode(x, y + 1));
    if (topEdge && spec.texture != 'buzz') {
      idx = dx < 14 ? 3 : 2;
    }
    if (botEdge) {
      idx = 0;
    } else if (dx > 10 && (x + y) % 2 == 0) {
      idx = math.max(0, idx - 1);
    }
    canvas.set(x, y, ramp[idx]);
  }

  if (style == 'side_part') {
    for (var y = lay.top - 8; y < lay.top + 7; y++) {
      final px = (_axis - 9 + (y - lay.top) * 0.35).toInt();
      if (mask.contains(_encode(px, y))) {
        canvas.set(px, y, _dark(hp.dark, 0.7));
        if (mask.contains(_encode(px + 1, y))) {
          canvas.set(px + 1, y, hp.hi);
        }
      }
    }
  }
}

void _drawBun(PixelCanvas canvas, _FaceLayout lay, String color) {
  final hp = _hairPalette[color] ?? _hairPalette['black']!;
  final ramp = [_dark(hp.dark, 0.82), hp.dark, hp.main, hp.hi];
  const cx = _axis;
  final cy = (lay.top - 12).toDouble();
  const r = 8.6;
  for (var y = (cy - r).toInt() - 1; y <= (cy + r).toInt() + 1; y++) {
    for (var x = 0; x < faceGrid; x++) {
      final dx = x + 0.5 - cx;
      final dy = y + 0.5 - cy;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > r) continue;
      var lum = _sphereLum(dx / r, dy / r) + 0.08;
      final strand = (x * 2 + y) % 5;
      if (strand == 0) {
        lum -= 0.18;
      } else if (strand == 2 && dx < 0) {
        lum += 0.10;
      }
      if (dy > r * 0.62) {
        canvas.set(x, y, (x + y) % 2 == 0 ? _dark(hp.dark, 0.7) : hp.dark);
      } else {
        canvas.set(x, y, _pick(ramp, lum, x, y));
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Giriş noktası
// ---------------------------------------------------------------------------

/// Yüzü 96x96 RGBA bayt dizisi olarak üretir.
Uint8List renderFacePixels(FaceTraits a) {
  final lay = _makeLayout(a);
  final ageLevel = a.age < 30 ? 0 : (a.age < 35 ? 1 : 2);
  final canvas = PixelCanvas(faceGrid);

  _drawHair(canvas, lay, a.hairStyle, a.hairColor, a.skinTone, back: true);
  _drawBody(canvas, lay, a.skinTone);
  _drawEars(canvas, lay, a.skinTone);
  _drawFaceBase(canvas, lay, a.skinTone);
  _drawFreckles(canvas, lay, a.skinTone, a.freckles, a.uid);
  _drawBlush(canvas, lay);
  _drawAgeLines(canvas, lay, a.skinTone, ageLevel);
  _drawNose(canvas, lay, a.skinTone);
  _drawMouth(canvas, lay, a.skinTone);
  _drawBeard(canvas, lay, a.beardType, a.beardColor);
  _drawEyes(canvas, lay, a.skinTone, a.eyeColor, ageLevel);
  _drawEyebrows(canvas, lay, a.eyebrowType, a.hairColor);
  final hairSpec = _hairSpecs[a.hairStyle];
  if (hairSpec != null && hairSpec.bun) {
    _drawBun(canvas, lay, a.hairColor);
  }
  _drawHair(canvas, lay, a.hairStyle, a.hairColor, a.skinTone);
  canvas.outline();

  return canvas.toRgbaBytes();
}
