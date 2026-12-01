"""Piksel-art oyuncu yüzü üretici (v4).

v3'e göre değişenler:
  * 96x96 grid (v3'ün 2 katı çözünürlük): her özellik çok daha fazla pikselle çiziliyor
  * Işık/gölge: 5 tonluk deri rampası + Bayer dithering, yüz/boyun/burun/kulak için hacimli gölgelendirme
  * Gözler: analitik göz kapakları, iris gradyanı, göz bebeği, ışık yansıması, kapak kıvrımı, göz çukuru
  * Kaşlar: kalınlık/kavis/eğim profilleriyle çizilen kaşlar (7 tip)
  * Yeni fiziksel seçenekler (hepsi CSV kolonu olarak verilebilir, verilmezse UID'den
    deterministik olarak seçilir, yani aynı oyuncu hep aynı yüzü alır):

      Skin_Tone      8 ton        Face_Type     8 tip      Chin_Type     5 çene
      Face_Build     3 dolgunluk  Eye_Shape     8 şekil    Eye_Color     7 renk
      Eye_Spacing    3 aralık     Eyebrow_Type  7 tip      Nose_Type     7 tip
      Mouth_Type     7 tip        Ear_Type      4 tip      Hair_Style   16 stil
      Hair_Color     9 renk       Beard_Type   13 tip      Beard_Color   7 renk
      Body_Build     4 yapı       Freckles      3 seviye
      Age            sayı (30+ yaş çizgileri, 35+ derin çizgiler)

  * --save-dna ile tüm seçimleri CSV'ye yazabilirsin (elle düzenlenebilir)
  * --workers ile çok çekirdekli üretim
"""

from __future__ import annotations

import argparse
import math
import random
import zlib
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass
from enum import Enum
from pathlib import Path

import pandas as pd
from PIL import Image

BASE_DIR = Path(__file__).resolve().parent
INPUT_CSV = BASE_DIR / "player_dataset.csv"
OUTPUT_DIR = BASE_DIR / "player_faces_v4"

GRID = 96
AXIS = GRID / 2  # simetri ekseni: 47. ve 48. piksel arası
RGBA = tuple[int, int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)


# =========================================================================== #
# Enum'lar
# =========================================================================== #
class SkinTone(str, Enum):
    PORCELAIN = "porcelain"
    LIGHT_TAN = "light_tan"
    OLIVE = "olive"
    MEDIUM_TAN = "medium_tan"
    BRONZE = "bronze"
    DARK_TAN = "dark_tan"
    DEEP_DARK = "deep_dark"
    EBONY = "ebony"


class FaceType(str, Enum):
    OVAL = "oval"
    SQUARE = "square"
    ROUND = "round"
    HEART = "heart"
    OBLONG = "oblong"
    DIAMOND = "diamond"
    TRIANGLE = "triangle"
    RECTANGLE = "rectangle"


class ChinType(str, Enum):
    SOFT = "soft"
    POINTED = "pointed"
    ROUND = "round"
    SQUARE = "square"
    CLEFT = "cleft"


class FaceBuild(str, Enum):
    SLIM = "slim"
    AVERAGE = "average"
    FULL = "full"


class EyeShape(str, Enum):
    ALMOND = "almond"
    ROUNDED = "rounded"
    MONOLID = "monolid"
    HOODED = "hooded"
    DEEP_SET = "deep_set"
    UPTURNED = "upturned"
    DOWNTURNED = "downturned"
    NARROW = "narrow"


class EyeSpacing(str, Enum):
    CLOSE = "close"
    AVERAGE = "average"
    WIDE = "wide"


class EyebrowType(str, Enum):
    STRAIGHT = "straight"
    CURVED = "curved"
    THICK = "thick"
    ARCHED = "arched"
    BUSHY = "bushy"
    THIN = "thin"
    ANGLED = "angled"


class NoseType(str, Enum):
    STRAIGHT = "straight"
    NARROW = "narrow"
    BROAD = "broad"
    BUTTON = "button"
    POINTED = "pointed"
    AQUILINE = "aquiline"
    FLAT = "flat"


class MouthType(str, Enum):
    NEUTRAL = "neutral"
    THIN = "thin"
    FULL = "full"
    WIDE = "wide"
    SMALL = "small"
    SMILE = "smile"
    SMIRK = "smirk"


class EarType(str, Enum):
    SMALL = "small"
    AVERAGE = "average"
    LARGE = "large"
    STICKOUT = "stickout"


class HairStyle(str, Enum):
    SHORT_CROP = "short_crop"
    CURLY_FADE = "curly_fade"
    WAVY_MEDIUM = "wavy_medium"
    LONG_BUN = "long_bun"
    BUZZ_CUT = "buzz_cut"
    BALD = "bald"
    SLICKED_BACK = "slicked_back"
    SIDE_PART = "side_part"
    QUIFF = "quiff"
    AFRO = "afro"
    MOHAWK = "mohawk"
    UNDERCUT = "undercut"
    LONG_STRAIGHT = "long_straight"
    DREADLOCKS = "dreadlocks"
    CORNROWS = "cornrows"
    BALDING = "balding"


class HairColor(str, Enum):
    BLACK = "black"
    DARK_BROWN = "dark_brown"
    LIGHT_BROWN = "light_brown"
    BLONDE = "blonde"
    RED = "red"
    AUBURN = "auburn"
    GREY = "grey"
    WHITE = "white"
    PLATINUM = "platinum"


class BeardType(str, Enum):
    NONE = "none"
    STUBBLE = "stubble"
    FULL_BEARD = "full_beard"
    GOATEE = "goatee"
    MUSTACHE = "mustache"
    ANCHOR = "anchor"
    CHINSTRAP = "chinstrap"
    VAN_DYKE = "van_dyke"
    SOUL_PATCH = "soul_patch"
    MUTTON_CHOPS = "mutton_chops"
    HANDLEBAR = "handlebar"
    LONG_BEARD = "long_beard"
    SIDEBURNS = "sideburns"


class BeardColor(str, Enum):
    BLACK = "black"
    DARK_BROWN = "dark_brown"
    LIGHT_BROWN = "light_brown"
    RED = "red"
    GREY = "grey"
    BLONDE = "blonde"
    WHITE = "white"


class BodyBuild(str, Enum):
    SLIM = "slim"
    AVERAGE = "average"
    BROAD = "broad"
    ATHLETIC = "athletic"


class Freckles(str, Enum):
    NONE = "none"
    LIGHT = "light"
    HEAVY = "heavy"


# =========================================================================== #
# Paletler
# =========================================================================== #
# (ana_ten, gölge_ten, ışık_ten, kontur)
SKIN_PALETTE: dict[SkinTone, tuple[RGBA, RGBA, RGBA, RGBA]] = {
    SkinTone.PORCELAIN: ((248, 218, 198, 255), (216, 174, 150, 255), (255, 234, 218, 255), (68, 42, 34, 255)),
    SkinTone.LIGHT_TAN: ((232, 185, 148, 255), (196, 144, 108, 255), (245, 206, 174, 255), (58, 36, 25, 255)),
    SkinTone.OLIVE: ((214, 168, 118, 255), (176, 128, 82, 255), (230, 188, 140, 255), (52, 34, 20, 255)),
    SkinTone.MEDIUM_TAN: ((198, 138, 86, 255), (160, 102, 56, 255), (218, 162, 112, 255), (46, 26, 16, 255)),
    SkinTone.BRONZE: ((170, 112, 62, 255), (130, 78, 38, 255), (192, 134, 82, 255), (40, 22, 12, 255)),
    SkinTone.DARK_TAN: ((142, 84, 36, 255), (104, 58, 22, 255), (168, 108, 56, 255), (32, 18, 10, 255)),
    SkinTone.DEEP_DARK: ((76, 44, 24, 255), (50, 28, 15, 255), (98, 60, 36, 255), (18, 11, 7, 255)),
    SkinTone.EBONY: ((60, 34, 22, 255), (38, 21, 13, 255), (82, 50, 32, 255), (14, 8, 6, 255)),
}

# (ana, koyu, parlama)
HAIR_PALETTE: dict[HairColor, tuple[RGBA, RGBA, RGBA]] = {
    HairColor.BLACK: ((32, 31, 31, 255), (14, 14, 14, 255), (72, 70, 76, 255)),
    HairColor.DARK_BROWN: ((78, 48, 28, 255), (48, 28, 15, 255), (112, 74, 44, 255)),
    HairColor.LIGHT_BROWN: ((142, 92, 50, 255), (102, 62, 32, 255), (178, 124, 74, 255)),
    HairColor.BLONDE: ((220, 180, 92, 255), (176, 134, 54, 255), (246, 216, 140, 255)),
    HairColor.RED: ((172, 56, 42, 255), (120, 34, 24, 255), (208, 92, 70, 255)),
    HairColor.AUBURN: ((122, 54, 32, 255), (84, 34, 20, 255), (160, 84, 52, 255)),
    HairColor.GREY: ((150, 152, 158, 255), (104, 106, 114, 255), (192, 194, 200, 255)),
    HairColor.WHITE: ((222, 222, 226, 255), (168, 170, 178, 255), (246, 246, 250, 255)),
    HairColor.PLATINUM: ((238, 224, 178, 255), (192, 178, 130, 255), (252, 244, 208, 255)),
}

BEARD_PALETTE: dict[BeardColor, tuple[RGBA, RGBA]] = {
    BeardColor.BLACK: ((32, 31, 31, 255), (14, 14, 14, 255)),
    BeardColor.DARK_BROWN: ((78, 48, 28, 255), (48, 28, 15, 255)),
    BeardColor.LIGHT_BROWN: ((142, 92, 50, 255), (102, 62, 32, 255)),
    BeardColor.RED: ((172, 56, 42, 255), (120, 34, 24, 255)),
    BeardColor.GREY: ((170, 174, 180, 255), (124, 128, 136, 255)),
    BeardColor.BLONDE: ((204, 164, 84, 255), (158, 118, 50, 255)),
    BeardColor.WHITE: ((224, 224, 228, 255), (172, 174, 182, 255)),
}

EYE_COLORS: dict[str, RGBA] = {
    "dark": (60, 44, 34, 255),
    "brown": (110, 68, 36, 255),
    "hazel": (140, 110, 50, 255),
    "green": (72, 132, 90, 255),
    "blue": (74, 120, 184, 255),
    "grey": (128, 140, 154, 255),
    "amber": (170, 112, 40, 255),
}

JERSEY = (200, 40, 46, 255)
JERSEY_DARK = (146, 24, 34, 255)
JERSEY_HI = (226, 80, 84, 255)
COLLAR = (240, 240, 244, 255)
WHITE_EYE: RGBA = (244, 244, 248, 255)


# =========================================================================== #
# Yardımcılar
# =========================================================================== #
LIGHT = (-0.496, -0.447, 0.745)  # ışık: sol-üst-ön
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def _mix(a: RGBA, b: RGBA, t: float) -> RGBA:
    return (
        int(a[0] + (b[0] - a[0]) * t),
        int(a[1] + (b[1] - a[1]) * t),
        int(a[2] + (b[2] - a[2]) * t),
        255,
    )


def _dark(c: RGBA, f: float) -> RGBA:
    return (int(c[0] * f), int(c[1] * f), int(c[2] * f), c[3])


def _alpha(c: RGBA, a: int) -> RGBA:
    return (c[0], c[1], c[2], a)


def _interp(points: tuple[tuple[float, float], ...], v: float) -> float:
    if v <= points[0][0]:
        return points[0][1]
    for (a, wa), (b, wb) in zip(points, points[1:]):
        if v <= b:
            return wa + (wb - wa) * (v - a) / (b - a)
    return points[-1][1]


def _pick(ramp: list[RGBA], lum: float, x: int, y: int) -> RGBA:
    """Rampadan lum (0..1) değerine göre renk seçer; ton geçişlerinde Bayer dithering uygular."""
    n = len(ramp)
    f = max(0.0, min(0.999, lum)) * (n - 1)
    lo = int(f)
    frac = f - lo
    thr = (BAYER[y & 3][x & 3] + 0.5) / 16
    return ramp[lo + 1] if (frac > thr and lo + 1 < n) else ramp[lo]


def _skin_ramp(skin: SkinTone) -> list[RGBA]:
    main, shade, hi, _ = SKIN_PALETTE[skin]
    return [_dark(shade, 0.80), shade, main, _mix(main, hi, 0.55), hi]


def _sphere_lum(nx: float, ny: float) -> float:
    nz = math.sqrt(max(0.0, 1 - nx * nx - ny * ny))
    d = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
    return max(0.0, min(1.0, 0.5 + (d - 0.745) * 0.7))


def _ellipse_pixels(cx: float, cy: float, rx: float, ry: float):
    """Elips içindeki piksellerle birlikte normalize koordinatları (-1..1) üretir."""
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            nx = (x + 0.5 - cx) / rx
            ny = (y + 0.5 - cy) / ry
            if nx * nx + ny * ny <= 1.0:
                yield x, y, nx, ny


# =========================================================================== #
# Tuval
# =========================================================================== #
class PixelCanvas:
    def __init__(self, size: int = GRID) -> None:
        self.size = size
        self.grid: list[list[RGBA]] = [[TRANSPARENT for _ in range(size)] for _ in range(size)]

    def set(self, x: int, y: int, color: RGBA) -> None:
        if not (0 <= x < self.size and 0 <= y < self.size) or color[3] == 0:
            return
        bg = self.grid[y][x]
        if color[3] == 255 or bg[3] == 0:
            self.grid[y][x] = color
            return
        a = color[3] / 255.0
        self.grid[y][x] = (
            int(color[0] * a + bg[0] * (1 - a)),
            int(color[1] * a + bg[1] * (1 - a)),
            int(color[2] * a + bg[2] * (1 - a)),
            max(bg[3], color[3]),
        )

    def sym(self, x: int, y: int, color: RGBA) -> None:
        self.set(x, y, color)
        self.set(self.size - 1 - x, y, color)

    def line(self, x0: float, y0: float, x1: float, y1: float, color: RGBA) -> None:
        n = int(max(abs(x1 - x0), abs(y1 - y0))) * 2 + 1
        for i in range(n + 1):
            t = i / n
            self.set(int(x0 + (x1 - x0) * t), int(y0 + (y1 - y0) * t), color)

    def outline(self, factor: float = 0.30) -> None:
        s = self.size
        add: dict[tuple[int, int], RGBA] = {}
        for y in range(s):
            for x in range(s):
                if self.grid[y][x][3] != 0:
                    continue
                cols = [
                    self.grid[ny][nx]
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                    if 0 <= nx < s and 0 <= ny < s and self.grid[ny][nx][3] >= 128
                ]
                if cols:
                    n = len(cols)
                    add[(x, y)] = (
                        int(sum(c[0] for c in cols) / n * factor),
                        int(sum(c[1] for c in cols) / n * factor),
                        int(sum(c[2] for c in cols) / n * factor),
                        255,
                    )
        for (x, y), c in add.items():
            self.grid[y][x] = c

    def to_image(self, scale_size: int = 384, background: RGBA | None = None) -> Image.Image:
        img = Image.new("RGBA", (self.size, self.size), TRANSPARENT)
        px = img.load()
        for y in range(self.size):
            for x in range(self.size):
                px[x, y] = self.grid[y][x]
        if background is not None:
            bg = Image.new("RGBA", img.size, background)
            bg.alpha_composite(img)
            img = bg
        return img.resize((scale_size, scale_size), resample=Image.Resampling.NEAREST)


# =========================================================================== #
# Nitelikler (CSV satırından çözülür; eksik olanlar UID'den deterministik seçilir)
# =========================================================================== #
@dataclass
class Attrs:
    uid: str
    skin: SkinTone
    face: FaceType
    chin: ChinType
    build_face: FaceBuild
    eye: EyeShape
    eye_color: str
    spacing: EyeSpacing
    brow: EyebrowType
    nose: NoseType
    mouth: MouthType
    ear: EarType
    hair_style: HairStyle
    hair_color: HairColor
    beard: BeardType
    beard_color: BeardColor
    body: BodyBuild
    freckles: Freckles
    age: int


# (CSV kolonu, Attrs alanı, Enum)
ENUM_COLUMNS: list[tuple[str, str, type[Enum]]] = [
    ("Skin_Tone", "skin", SkinTone),
    ("Face_Type", "face", FaceType),
    ("Chin_Type", "chin", ChinType),
    ("Face_Build", "build_face", FaceBuild),
    ("Eye_Shape", "eye", EyeShape),
    ("Eye_Spacing", "spacing", EyeSpacing),
    ("Eyebrow_Type", "brow", EyebrowType),
    ("Nose_Type", "nose", NoseType),
    ("Mouth_Type", "mouth", MouthType),
    ("Ear_Type", "ear", EarType),
    ("Hair_Style", "hair_style", HairStyle),
    ("Hair_Color", "hair_color", HairColor),
    ("Beard_Type", "beard", BeardType),
    ("Beard_Color", "beard_color", BeardColor),
    ("Body_Build", "body", BodyBuild),
    ("Freckles", "freckles", Freckles),
]

# Kolon eksikse kullanılacak ağırlıklar (Enum üye sırasına göre)
DEFAULT_WEIGHTS: dict[str, list[float]] = {
    "Hair_Color": [30, 25, 14, 9, 5, 5, 6, 2, 4],
    "Beard_Type": [40, 12, 10, 6, 6, 5, 4, 3, 3, 2, 2, 2, 5],
    "Beard_Color": [30, 28, 16, 6, 10, 6, 4],
    "Chin_Type": [35, 15, 20, 18, 12],
    "Face_Build": [25, 50, 25],
    "Eye_Spacing": [20, 60, 20],
    "Ear_Type": [20, 50, 20, 10],
    "Body_Build": [25, 40, 20, 15],
    "Freckles": [80, 13, 7],
}

_EYE_COLOR_WEIGHTS = {
    "light": [10, 25, 15, 15, 25, 10, 0],
    "mid": [30, 38, 14, 7, 4, 3, 4],
    "dark": [55, 36, 5, 1, 1, 1, 1],
}
_EYE_COLOR_NAMES = list(EYE_COLORS.keys())


def _isnull(v) -> bool:
    return v is None or (isinstance(v, float) and math.isnan(v)) or str(v).strip() == ""


def _rng(uid: str, key: str) -> random.Random:
    return random.Random(zlib.crc32(f"{uid}:{key}".encode()))


def resolve_attrs(row: pd.Series) -> Attrs:
    uid_raw = row.get("UID")
    uid = str(row.name) if _isnull(uid_raw) else str(uid_raw)

    vals: dict[str, object] = {}
    for col, field, cls in ENUM_COLUMNS:
        v = row.get(col)
        chosen = None
        if not _isnull(v):
            try:
                chosen = cls(str(v).strip().lower())
            except ValueError:
                chosen = None
        if chosen is None:
            members = list(cls)
            chosen = _rng(uid, col).choices(members, weights=DEFAULT_WEIGHTS.get(col), k=1)[0]
        vals[field] = chosen

    skin: SkinTone = vals["skin"]  # type: ignore[assignment]
    ec = row.get("Eye_Color")
    if _isnull(ec) or str(ec).strip().lower() not in EYE_COLORS:
        group = "light" if skin in (SkinTone.PORCELAIN, SkinTone.LIGHT_TAN) else (
            "mid" if skin in (SkinTone.OLIVE, SkinTone.MEDIUM_TAN, SkinTone.BRONZE) else "dark")
        eye_color = _rng(uid, "Eye_Color").choices(_EYE_COLOR_NAMES, weights=_EYE_COLOR_WEIGHTS[group], k=1)[0]
    else:
        eye_color = str(ec).strip().lower()

    age = None
    av = row.get("Age")
    if not _isnull(av):
        try:
            age = int(float(av))
        except (TypeError, ValueError):
            age = None
    if age is None or not (14 <= age <= 60):
        age = _rng(uid, "Age").randint(18, 37)

    return Attrs(uid=uid, eye_color=eye_color, age=age, **vals)  # type: ignore[arg-type]


def add_missing_attributes(df: pd.DataFrame) -> pd.DataFrame:
    """Eksik fiziksel kolonları UID'den üretilen değerlerle doldurur (CSV'ye kaydedip elle düzenleyebilirsin)."""
    out = df.drop(columns=["Scar", "Mole"], errors="ignore")  # eski CSV'lerdeki yara/ben kolonları çıktıya taşınmaz
    attrs = [resolve_attrs(r) for _, r in df.iterrows()]
    for col, field, _ in ENUM_COLUMNS:
        out[col] = [getattr(a, field).value for a in attrs]
    out["Eye_Color"] = [a.eye_color for a in attrs]
    out["Age"] = [a.age for a in attrs]
    return out


# =========================================================================== #
# Yüz geometrisi
# =========================================================================== #
@dataclass(frozen=True)
class FaceGeom:
    height: int
    profile: tuple[tuple[float, float], ...]  # (t, yarım_genişlik)


FACE_TOP = 26

FACE_GEOM: dict[FaceType, FaceGeom] = {
    FaceType.OVAL: FaceGeom(52, ((0, 16.0), (0.12, 20.0), (0.40, 22.0), (0.62, 20.8), (0.80, 16.4), (0.92, 11.6), (1.0, 6.8))),
    FaceType.SQUARE: FaceGeom(50, ((0, 18.0), (0.12, 21.6), (0.40, 23.2), (0.72, 22.8), (0.90, 20.0), (1.0, 15.2))),
    FaceType.ROUND: FaceGeom(48, ((0, 14.0), (0.12, 20.8), (0.45, 24.0), (0.70, 22.0), (0.88, 17.2), (1.0, 10.0))),
    FaceType.HEART: FaceGeom(52, ((0, 16.8), (0.12, 22.4), (0.35, 23.6), (0.60, 18.8), (0.80, 12.8), (1.0, 5.2))),
    FaceType.OBLONG: FaceGeom(58, ((0, 15.2), (0.10, 19.2), (0.50, 20.8), (0.80, 18.0), (1.0, 10.4))),
    FaceType.DIAMOND: FaceGeom(52, ((0, 12.0), (0.15, 17.6), (0.38, 23.6), (0.65, 18.8), (0.85, 12.0), (1.0, 5.2))),
    FaceType.TRIANGLE: FaceGeom(52, ((0, 13.0), (0.12, 16.5), (0.40, 20.4), (0.70, 22.4), (0.90, 19.0), (1.0, 12.5))),
    FaceType.RECTANGLE: FaceGeom(58, ((0, 17.6), (0.12, 20.8), (0.45, 22.0), (0.80, 21.0), (0.93, 18.4), (1.0, 13.6))),
}

FULLNESS = {FaceBuild.SLIM: -0.08, FaceBuild.AVERAGE: 0.0, FaceBuild.FULL: 0.09}


def _chin_factor(chin: ChinType, u: float) -> float:
    if chin == ChinType.POINTED:
        return 1 - 0.30 * u
    if chin == ChinType.ROUND:
        return 1 + 0.16 * u
    if chin in (ChinType.SQUARE, ChinType.CLEFT):
        return 1 + 0.28 * u
    return 1.0


@dataclass(frozen=True)
class EyeSpec:
    w: float
    h: float
    tilt: float
    p_up: float
    p_lo: float
    crease: int      # 0 yok, 1 normal, 2 kapaklı (kıvrım gölgesi)
    socket: float    # göz çukuru gölgesi
    lid: float       # üst kapak ağırlığı
    brow_gap: float  # göz ile kaş arası


EYE_SPECS: dict[EyeShape, EyeSpec] = {
    EyeShape.ALMOND: EyeSpec(12, 6.2, 1.2, 0.55, 0.9, 1, 0.0, 0.0, 4.6),
    EyeShape.ROUNDED: EyeSpec(11, 8.2, 0.0, 0.45, 0.6, 1, 0.0, 0.0, 5.4),
    EyeShape.MONOLID: EyeSpec(12, 5.0, 0.8, 0.70, 0.9, 0, 0.0, 1.0, 4.6),
    EyeShape.HOODED: EyeSpec(12, 5.4, 0.4, 0.60, 0.9, 2, 0.0, 1.6, 3.6),
    EyeShape.DEEP_SET: EyeSpec(11, 5.6, 0.2, 0.60, 0.9, 1, 1.0, 0.0, 3.2),
    EyeShape.UPTURNED: EyeSpec(12, 6.0, 2.6, 0.55, 0.9, 1, 0.0, 0.0, 4.8),
    EyeShape.DOWNTURNED: EyeSpec(12, 6.0, -2.4, 0.55, 0.9, 1, 0.0, 0.0, 4.4),
    EyeShape.NARROW: EyeSpec(11, 4.2, 0.6, 0.70, 0.9, 1, 0.0, 0.3, 4.4),
}
EYE_DX = {EyeSpacing.CLOSE: 9.4, EyeSpacing.AVERAGE: 11.0, EyeSpacing.WIDE: 13.0}


@dataclass(frozen=True)
class NoseSpec:
    length: float
    wing: float      # kanat aralığı (toplam)
    tip: float       # uç yarıçapı
    nostril: float   # burun deliği yan mesafesi
    bridge: float    # sırt genişliği
    bump: float = 0.0


NOSE_SPECS: dict[NoseType, NoseSpec] = {
    NoseType.STRAIGHT: NoseSpec(18, 9.5, 3.2, 3.2, 4.5),
    NoseType.NARROW: NoseSpec(19, 7.5, 2.6, 2.6, 3.5),
    NoseType.BROAD: NoseSpec(16, 13.0, 4.2, 4.2, 6.0),
    NoseType.BUTTON: NoseSpec(13, 9.0, 3.6, 3.0, 4.0),
    NoseType.POINTED: NoseSpec(20, 8.0, 2.2, 2.8, 4.0),
    NoseType.AQUILINE: NoseSpec(19, 9.5, 3.2, 3.2, 4.5, 1.0),
    NoseType.FLAT: NoseSpec(14, 12.0, 3.8, 4.5, 6.5),
}


@dataclass(frozen=True)
class MouthSpec:
    w: float
    tu: float
    tl: float
    smile: float
    smirk: float = 0.0


MOUTH_SPECS: dict[MouthType, MouthSpec] = {
    MouthType.NEUTRAL: MouthSpec(15, 2.6, 3.6, 0.6),
    MouthType.THIN: MouthSpec(14, 1.8, 2.4, 0.2),
    MouthType.FULL: MouthSpec(17, 3.6, 4.8, 0.5),
    MouthType.WIDE: MouthSpec(21, 2.8, 3.6, 0.8),
    MouthType.SMALL: MouthSpec(11.5, 2.4, 3.2, 0.5),
    MouthType.SMILE: MouthSpec(18, 2.6, 3.8, 2.6),
    MouthType.SMIRK: MouthSpec(16, 2.6, 3.6, 0.3, 2.6),
}


@dataclass(frozen=True)
class EarSpec:
    rx: float
    ry: float
    out: float


EAR_SPECS: dict[EarType, EarSpec] = {
    EarType.SMALL: EarSpec(3.0, 6.2, 0.0),
    EarType.AVERAGE: EarSpec(3.8, 7.5, 0.0),
    EarType.LARGE: EarSpec(4.6, 9.2, 0.6),
    EarType.STICKOUT: EarSpec(4.0, 8.0, 2.8),
}

BUILD_SPECS = {  # (boyun yarım genişlik, omuz yarım genişlik)
    BodyBuild.SLIM: (7.2, 32.0),
    BodyBuild.AVERAGE: (10.0, 40.0),
    BodyBuild.BROAD: (13.0, 48.0),
    BodyBuild.ATHLETIC: (15.6, 48.0),
}


@dataclass
class FaceLayout:
    face: FaceType
    chin: ChinType
    fullness: float
    top: int
    H: int
    bottom: int
    eye: EyeSpec
    eye_y: int
    eye_dx: float
    nose: NoseSpec
    nose_y: int
    mouth: MouthSpec
    mouth_y: int
    ear: EarSpec
    neck_hw: float
    shoulder_hw: float

    def hw(self, y: int) -> float | None:
        g = FACE_GEOM[self.face]
        t = (y - self.top + 0.5) / g.height
        if t < 0 or t > 1:
            return None
        w = _interp(g.profile, t)
        if t < 0.14:  # yuvarlak kafa tepesi
            w *= 0.18 + 0.82 * math.sqrt(max(0.0, 1 - ((0.14 - t) / 0.14) ** 2))
        w *= 1 + self.fullness * (0.4 + 0.6 * t)
        if t > 0.8:
            w *= _chin_factor(self.chin, (t - 0.8) / 0.2)
        return w


def make_layout(a: Attrs) -> FaceLayout:
    g = FACE_GEOM[a.face]
    eye = EYE_SPECS[a.eye]
    nose = NOSE_SPECS[a.nose]
    top = FACE_TOP
    eye_y = top + round(0.43 * g.height)
    neck_hw, shoulder_hw = BUILD_SPECS[a.body]
    return FaceLayout(
        face=a.face, chin=a.chin, fullness=FULLNESS[a.build_face], top=top, H=g.height,
        bottom=top + g.height - 1, eye=eye, eye_y=eye_y, eye_dx=EYE_DX[a.spacing],
        nose=nose, nose_y=eye_y + round(0.15 * g.height + nose.length * 0.15),
        mouth=MOUTH_SPECS[a.mouth], mouth_y=top + round(0.80 * g.height),
        ear=EAR_SPECS[a.ear], neck_hw=neck_hw, shoulder_hw=shoulder_hw,
    )


# =========================================================================== #
# Gövde, kulak, yüz tabanı
# =========================================================================== #
def _draw_body(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone) -> None:
    ramp = _skin_ramp(skin)
    nhw, shw = lay.neck_hw, lay.shoulder_hw

    # Boyun (çene altı gölgesiyle)
    for y in range(lay.bottom - 12, GRID):
        s = max(0.0, 1 - (y - (lay.bottom - 8)) / 16.0)
        for x in range(GRID):
            dx = x + 0.5 - AXIS
            if abs(dx) > nhw:
                continue
            nx = dx / nhw
            nz = math.sqrt(max(0.05, 1 - nx * nx))
            d = nx * LIGHT[0] + nz * LIGHT[2]
            lum = 0.5 + (d - 0.745) * 0.5 - 0.40 * s
            canvas.set(x, y, _pick(ramp, lum, x, y))

    # Forma
    sy = min(lay.bottom + 5, 84)
    slope = (shw - nhw - 5) / 13.0
    jr = [_dark(JERSEY_DARK, 0.8), JERSEY_DARK, JERSEY, JERSEY_HI]
    crx, cry, ccy = nhw + 3.4, 8.0, sy + 2.0
    for y in range(sy, GRID):
        k = y - sy
        hw = min(shw, nhw + 5 + k * slope)
        for x in range(GRID):
            dx = x + 0.5 - AXIS
            adx = abs(dx)
            if adx > hw:
                continue
            yc = y + 0.5
            e_out = (dx / crx) ** 2 + ((yc - ccy) / cry) ** 2
            e_in = (dx / (crx - 3.0)) ** 2 + ((yc - ccy) / (cry - 3.0)) ** 2
            if e_out <= 1.0 and yc < ccy:
                continue  # yakanın arka kısmı: boyun görünür
            if e_in <= 1.0:
                canvas.set(x, y, _pick(ramp, 0.30 - 0.06 * (dx / nhw), x, y))
            elif e_out <= 1.0:
                canvas.set(x, y, _pick([_dark(COLLAR, 0.78), _dark(COLLAR, 0.9), COLLAR], 0.75 - 0.35 * (dx / crx), x, y))
            elif k >= 4 and hw - 9 <= adx <= hw - 6.5:
                canvas.set(x, y, COLLAR if dx < 0 or (x + y) % 2 == 0 else _dark(COLLAR, 0.85))
            else:
                canvas.set(x, y, _pick(jr, 0.66 - 0.42 * (dx / shw), x, y))


def _draw_ears(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone) -> None:
    ramp = _skin_ramp(skin)
    sp = lay.ear
    ycen = lay.eye_y + 6
    w = lay.hw(int(ycen)) or 20.0
    for side in (-1, 1):
        cx = AXIS + side * (w + sp.rx * 0.35 + sp.out)
        for x, y, nx, ny in _ellipse_pixels(cx, ycen, sp.rx, sp.ry):
            lum = _sphere_lum(nx * 0.6, ny * 0.6) - (0.16 if side > 0 else 0.0)
            inner = ((nx + side * 0.30) / 0.45) ** 2 + (ny / 0.62) ** 2
            if inner <= 1.0:
                lum -= 0.28
            canvas.set(x, y, _pick(ramp, lum, x, y))


def _draw_face_base(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone) -> None:
    ramp = _skin_ramp(skin)
    for y in range(lay.top, lay.bottom + 1):
        w = lay.hw(y)
        if w is None:
            continue
        t = (y - lay.top + 0.5) / lay.H
        for x in range(GRID):
            dx = x + 0.5 - AXIS
            if abs(dx) > w:
                continue
            nx = max(-1.0, min(1.0, dx / w))
            ny = (t - 0.40) * 1.1
            nz = math.sqrt(max(0.06, 1 - 0.9 * nx * nx))
            nl = math.sqrt((0.95 * nx) ** 2 + ny * ny + nz * nz)
            d = (0.95 * nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / nl
            lum = 0.5 + (d - 0.745) * 0.5
            lum += 0.20 * math.exp(-(((nx + 0.15) / 0.45) ** 2 + ((t - 0.14) / 0.10) ** 2))  # alın
            lum += 0.12 * math.exp(-(((nx + 0.55) / 0.25) ** 2 + ((t - 0.50) / 0.10) ** 2))  # elmacık
            canvas.set(x, y, _pick(ramp, lum, x, y))

    if lay.chin == ChinType.CLEFT:  # çene çukuru
        main, shade, _, _ = SKIN_PALETTE[skin]
        for y in range(lay.bottom - 7, lay.bottom - 1):
            canvas.set(47, y, _alpha(shade, 150))
            canvas.set(48, y, _alpha(_dark(shade, 0.8), 120))


# =========================================================================== #
# Yüz detayları: yaş çizgileri, çil
# =========================================================================== #
def _draw_age_lines(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone, level: int) -> None:
    if level == 0:
        return
    _, shade, _, _ = SKIN_PALETTE[skin]
    col = _alpha(_dark(shade, 0.82), 70 if level == 1 else 105)
    top = lay.top
    ys = [top + 11] if level == 1 else [top + 9, top + 12]
    for yb in ys:  # alın çizgileri
        for x in range(36, 60):
            dx = abs(x + 0.5 - AXIS)
            if dx <= 11:
                canvas.set(x, int(yb + 0.012 * dx * dx), col)
    for side in (-1, 1):  # kaz ayağı
        xo = AXIS + side * (lay.eye_dx + 6)
        for dy, ex, ey in ((-1, 6, -3), (1, 6.5, 1.2), (3, 6, 5)):
            canvas.line(xo + side * 1.5, lay.eye_y + dy, xo + side * ex, lay.eye_y + ey, col)
    if level == 2:
        for side in (-1, 1):  # nazolabial çizgiler + göz altı torbası
            x0, y0 = AXIS + side * (lay.nose.wing / 2 + 2), lay.nose_y + 1
            x1, y1 = AXIS + side * (lay.mouth.w / 2 + 3), lay.mouth_y - 1
            for i in range(25):
                t = i / 24
                canvas.set(int(x0 + (x1 - x0) * t + side * 3 * math.sin(math.pi * t)), int(y0 + (y1 - y0) * t), col)
            cx = AXIS + side * lay.eye_dx
            for x in range(int(cx - 5), int(cx + 5)):
                canvas.set(x, int(lay.eye_y + 7.5 + 0.06 * (x - cx) ** 2 * 0.3), _alpha(col, 70))


def _draw_blush(canvas: PixelCanvas, lay: FaceLayout) -> None:
    cy = lay.nose_y + 1
    for x, y, nx, ny in _ellipse_pixels(AXIS - 16, cy, 5.6, 3.2):
        canvas.sym(x, y, (214, 96, 96, 40))


def _draw_freckles(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone, level: Freckles, uid: str) -> None:
    if level == Freckles.NONE:
        return
    main, shade, _, _ = SKIN_PALETTE[skin]
    col = _mix(main, (120, 70, 36, 255), 0.55)
    rng = _rng(uid, "freckle_pos")
    n = 26 if level == Freckles.LIGHT else 62
    for _ in range(n):
        side = rng.choice((-1, 1))
        if rng.random() < 0.30:
            x, y = AXIS + rng.uniform(-5.5, 5.5), lay.nose_y + rng.uniform(-9, 0)
        else:
            x, y = AXIS + side * rng.uniform(6, 20), lay.nose_y + rng.uniform(-6, 5)
        canvas.set(int(x), int(y), _alpha(col, rng.choice((120, 160, 200))))


# =========================================================================== #
# Burun, ağız
# =========================================================================== #
def _draw_nose(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone) -> None:
    main, shade, hi, outline = SKIN_PALETTE[skin]
    ramp = _skin_ramp(skin)
    sp = lay.nose
    ny = lay.nose_y
    dark = _mix(shade, outline, 0.5)
    top_y = lay.eye_y + 4
    bw = sp.bridge / 2

    for y in range(top_y, ny - 3):  # sırt: solda ışık, sağda gölge
        t = (y - top_y) / max(1, (ny - 3 - top_y))
        w = bw * (0.7 + 0.3 * t)
        xl = int(round(AXIS - w))
        xr = int(round(AXIS + w)) - 1
        canvas.set(xl, y, _alpha(hi, 110))
        canvas.set(xl + 1, y, _alpha(hi, 60))
        canvas.set(xr, y, _alpha(shade, 150))
        canvas.set(xr - 1, y, _alpha(shade, 80))

    if sp.bump:  # kemerli burun
        by = top_y + int((ny - top_y) * 0.35)
        for x, y, _, _ in _ellipse_pixels(AXIS - 0.5, by, 3.0, 2.4):
            canvas.set(x, y, _alpha(hi, 110))
        for x in range(int(AXIS + 1), int(AXIS + bw + 2)):
            canvas.set(x, by + 3, _alpha(shade, 150))

    for side in (-1, 1):  # burun kanatları
        for x, y, nx, nyy in _ellipse_pixels(AXIS + side * sp.wing / 2, ny - 0.5, 3.2, 3.0):
            canvas.set(x, y, _pick(ramp, _sphere_lum(nx, nyy) + (0.05 if side < 0 else -0.05), x, y))
    for x, y, nx, nyy in _ellipse_pixels(AXIS, ny - 1.8, sp.tip + 1.2, sp.tip):  # uç
        canvas.set(x, y, _pick(ramp, _sphere_lum(nx, nyy) + 0.06, x, y))
    for side in (-1, 1):  # burun delikleri
        for x, y, _, _ in _ellipse_pixels(AXIS + side * sp.nostril, ny + 1.6, 1.7, 1.1):
            canvas.set(x, y, dark)
    for x in range(int(AXIS - sp.wing / 2) - 1, int(AXIS + sp.wing / 2) + 2):  # alt gölge
        if abs(x + 0.5 - AXIS) <= sp.wing / 2 + 0.5:
            canvas.set(x, ny + 3, _alpha(shade, 120))
            canvas.set(x, ny + 4, _alpha(shade, 60))


def _draw_mouth(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone) -> None:
    main, shade, _, _ = SKIN_PALETTE[skin]
    sp = lay.mouth
    lip = _mix(main, (176, 70, 76, 255), 0.55)
    lip_up = _dark(lip, 0.78)
    lip_hi = _mix(lip, (255, 210, 210, 255), 0.30)
    line = _dark(lip, 0.42)
    my = lay.mouth_y
    half = sp.w / 2
    for x in range(int(AXIS - half) - 1, int(AXIS + half) + 2):
        s = (x + 0.5 - AXIS) / half
        if abs(s) > 1:
            continue
        ym = (my - sp.smile * s * s - sp.smirk * max(0.0, s) ** 2 + sp.smirk * 0.4 * max(0.0, -s) ** 2)
        top = ym - sp.tu * ((1 - s * s) ** 0.7) * (0.72 + 0.28 * min(1.0, abs(s) * 3.5))
        bot = ym + sp.tl * ((1 - s * s) ** 0.8)
        for y in range(int(top) - 1, int(bot) + 4):
            yc = y + 0.5
            if top <= yc < ym - 0.55:
                canvas.set(x, y, lip_up)
            elif abs(yc - ym) <= 0.55:
                canvas.set(x, y, line)
            elif ym < yc <= bot:
                canvas.set(x, y, lip_hi if (abs(s) < 0.4 and yc <= ym + 0.55 * sp.tl) else lip)
            elif bot < yc <= bot + 2.4 and abs(s) < 0.55:
                canvas.set(x, y, _alpha(shade, 110))


# =========================================================================== #
# Sakal
# =========================================================================== #
def _in_mustache(y: int, adx: float, my: int, handlebar: bool) -> tuple[bool, bool]:
    """(maske_içinde, alt_satır_mı)"""
    yc_ = y + 0.5
    if handlebar:
        if adx > 14.5:
            return False, False
        yc = my - 4.6 + 0.12 * adx if adx <= 9 else my - 4.6 + 0.12 * 9 - (adx - 9) * 1.1
        half = 2.8 - 0.12 * adx if adx <= 9 else 2.0
    else:
        if adx > 11:
            return False, False
        yc = my - 4.6 + 0.12 * adx
        half = max(1.2, 2.8 - 0.12 * adx)
    return abs(yc_ - yc) <= half, yc_ > yc + 0.4


def _draw_beard(canvas: PixelCanvas, lay: FaceLayout, beard: BeardType, color: BeardColor) -> None:
    if beard == BeardType.NONE:
        return
    b_main, b_dark = BEARD_PALETTE[color]
    b_hi = _mix(b_main, (255, 255, 255, 255), 0.18)
    my, ey, bottom = lay.mouth_y, lay.eye_y, lay.bottom
    tu, tl, mw = lay.mouth.tu, lay.mouth.tl, lay.mouth.w
    long_b = beard == BeardType.LONG_BEARD
    pad = 1.0 if beard in (BeardType.FULL_BEARD, BeardType.CHINSTRAP, BeardType.LONG_BEARD) else 0.0
    ext = 0.06 if long_b else 0.15
    y_end = bottom + (20 if long_b else 8)
    hole_cy = my + (tl - tu) * 0.5
    hx, hy = mw / 2 + 2.2, max(tu, tl) + 2.0  # sadece dudak çevresi açık kalır

    def hw_at(y: int) -> float | None:
        w = lay.hw(y)
        if w is not None:
            return w + pad
        if y > bottom:
            last = lay.hw(bottom) or 6.0
            w = last * (1 - (y - bottom) * ext) + pad
            return w if w > 1.0 else None
        return None

    for y in range(ey - 8, y_end + 1):
        w = hw_at(y)
        if w is None:
            continue
        for x in range(GRID):
            dx = x + 0.5 - AXIS
            adx = abs(dx)
            if adx > w:
                continue
            edge = w - adx
            hit = False
            tone, a = b_main, 255

            if beard == BeardType.STUBBLE:
                near_mouth = adx <= mw / 2 + 1 and my - 3 <= y <= my + tl + 3
                if ey + 10 <= y <= bottom and (x + y) % 2 == 0 and not near_mouth:
                    hit, tone = True, b_dark
                    a = 120 if (edge < 6 or y >= bottom - 6) else 70

            elif beard in (BeardType.FULL_BEARD, BeardType.LONG_BEARD):
                hole = (adx / hx) ** 2 + ((y + 0.5 - hole_cy) / hy) ** 2 <= 1.0
                if not hole and (y >= ey + 14 or (y >= ey - 2 and edge <= 4.8)):
                    hit = True

            elif beard == BeardType.GOATEE:
                gw = max(3.2, 7.0 - (y - (my + tl + 2)) * 0.45)
                if my + tl + 2 <= y <= bottom + 2 and adx <= gw:
                    hit = True

            elif beard in (BeardType.MUSTACHE, BeardType.HANDLEBAR, BeardType.ANCHOR, BeardType.VAN_DYKE):
                inside, low = _in_mustache(y, adx, my, beard == BeardType.HANDLEBAR)
                if inside:
                    hit, tone = True, (b_dark if low else b_main)
                elif beard == BeardType.ANCHOR:
                    if my - 1 <= y <= my + tl + 4 and 7.2 <= adx <= 9.6:
                        hit = True
                    elif my + tl + 6 <= y <= bottom + 2 and adx <= 3.6:
                        hit = True
                elif beard == BeardType.VAN_DYKE:
                    gw = max(2.6, 5.4 - (y - (my + tl + 4)) * 0.4)
                    if my + tl + 4 <= y <= bottom + 2 and adx <= gw:
                        hit = True

            elif beard == BeardType.CHINSTRAP:
                if ey + 6 <= y <= bottom + 2 and (edge <= 4.0 or y >= bottom - 3):
                    hit = True

            elif beard == BeardType.SOUL_PATCH:
                if my + tl + 2 <= y <= my + tl + 9 and adx <= 2.6:
                    hit = True

            elif beard == BeardType.MUTTON_CHOPS:
                if ey - 8 <= y <= my + 4 and edge <= 6.0 + (y - ey) * 0.15:
                    hit = True

            elif beard == BeardType.SIDEBURNS:
                if ey - 8 <= y <= ey + 12 and edge <= 3.6:
                    hit = True

            if not hit:
                continue
            if tone is b_main and a == 255:  # tüylü doku
                n = (x * 5 + y * 11) % 7
                if edge < 2.6 or y > bottom:
                    tone = b_dark
                elif n == 0:
                    tone = b_dark
                elif n == 1 and dx < 0:
                    tone = b_hi
            canvas.set(x, y, tone if a == 255 else _alpha(tone, a))


# =========================================================================== #
# Göz ve kaş
# =========================================================================== #
def _draw_eye(canvas: PixelCanvas, cx: float, cy: float, sp: EyeSpec, mirror: bool,
              skin: SkinTone, iris_col: RGBA, age_level: int) -> None:
    main, shade, hi, outline = SKIN_PALETTE[skin]
    half = sp.w / 2
    lash = _mix(outline, (0, 0, 0, 255), 0.2)
    crease_col = _dark(shade, 0.78)
    lower_col = _alpha(_mix(shade, outline, 0.4), 190)
    iris_d = _dark(iris_col, 0.55)
    iris_l = _mix(iris_col, (255, 255, 255, 255), 0.22)
    pupil = (14, 12, 14, 255)
    ri = min(sp.h * 0.5 + 0.9, 5.0)
    pr = ri * 0.45
    icy = cy + 0.6
    hl = (cx - ri * 0.38, icy - ri * 0.42)

    for x in range(int(cx - half) - 3, int(cx + half) + 4):
        xc = x + 0.5
        s = (xc - cx) / half
        if mirror:
            s = -s
        if abs(s) > 1.0:
            continue
        e = 1 - s * s
        shift = sp.tilt * s * 0.5
        yu = cy + shift - sp.h * 0.55 * (e ** sp.p_up) + sp.lid * 0.9 * (e ** 0.5)
        yl = cy + shift + sp.h * 0.45 * (e ** sp.p_lo)

        if sp.socket > 0:  # göz çukuru gölgesi
            for y in range(int(yu - 7), int(yu)):
                canvas.set(x, y, _alpha(_dark(shade, 0.7), int(60 * sp.socket)))

        for y in range(int(yu) - 1, int(yl) + 2):
            yc = y + 0.5
            if not (yu <= yc <= yl):
                continue
            dist = math.hypot(xc - cx, yc - icy)
            if dist <= ri:
                if dist <= pr:
                    col = pupil
                else:
                    t = (yc - (icy - ri)) / (2 * ri)
                    col = _mix(iris_d, iris_l, max(0.0, min(1.0, t)))
                    if dist > ri - 1.0:
                        col = _dark(col, 0.7)
                if math.hypot(xc - hl[0], yc - hl[1]) <= 1.15:
                    col = (255, 255, 255, 255)
            else:
                col = WHITE_EYE
                sh = max(0.0, 1 - (yc - yu) / 2.6)
                col = _mix(col, (170, 150, 160, 255), 0.45 * sh)
                if s > 0.78:
                    col = _mix(col, (226, 160, 160, 255), 0.5)
            canvas.set(x, y, col)

        lt = 1.3 + (1.0 if s < -0.5 else 0.0)  # üst kirpik çizgisi (dış uçta kalın)
        for y in range(int(yu) - 2, int(yu + lt) + 2):
            if yu - 0.4 <= y + 0.5 <= yu + lt:
                canvas.set(x, y, lash)
        for y in range(int(yl) - 1, int(yl) + 2):  # alt kapak
            if yl - 0.2 <= y + 0.5 <= yl + 0.8:
                canvas.set(x, y, lower_col)

        if sp.crease == 1 and -0.95 < s < 0.9:
            yl_c = yu - 2.7 - 0.8 * (e ** 0.5)
            for y in range(int(yl_c) - 1, int(yl_c) + 2):
                if abs(y + 0.5 - yl_c) <= 0.55:
                    canvas.set(x, y, _alpha(crease_col, 200))
        elif sp.crease == 2:
            for y in range(int(yu) - 6, int(yu)):
                if yu - 4.2 <= y + 0.5 <= yu - 0.4:
                    canvas.set(x, y, _alpha(crease_col, 105))
                elif abs(y + 0.5 - (yu - 4.6)) <= 0.5:
                    canvas.set(x, y, _alpha(crease_col, 190))
        elif sp.crease == 0 and sp.lid > 0:  # tek kapak: düz parlak kapak
            for y in range(int(yu) - 5, int(yu)):
                if yu - 3.2 <= y + 0.5 <= yu - 0.4:
                    canvas.set(x, y, _alpha(hi, 70))
        if age_level == 2 and abs(s) < 0.8:
            canvas.set(x, int(yl + 2.5), _alpha(crease_col, 70))


def _draw_eyes(canvas: PixelCanvas, lay: FaceLayout, skin: SkinTone, eye_color: str, age_level: int) -> None:
    iris = EYE_COLORS[eye_color]
    for side in (-1, 1):
        _draw_eye(canvas, AXIS + side * lay.eye_dx, lay.eye_y, lay.eye, side > 0, skin, iris, age_level)


@dataclass(frozen=True)
class BrowSpec:
    length: float
    thick: float
    arch: float
    peak: float
    tilt: float
    hairy: bool = False


BROW_SPECS: dict[EyebrowType, BrowSpec] = {
    EyebrowType.STRAIGHT: BrowSpec(15, 2.6, 0.0, 0.5, 0.0),
    EyebrowType.CURVED: BrowSpec(15, 2.8, 2.2, 0.45, 0.5),
    EyebrowType.THICK: BrowSpec(16, 4.6, 1.2, 0.5, 0.5),
    EyebrowType.ARCHED: BrowSpec(15, 2.6, 3.8, 0.62, 1.0),
    EyebrowType.BUSHY: BrowSpec(16, 5.2, 1.0, 0.5, 0.3, True),
    EyebrowType.THIN: BrowSpec(15, 1.6, 1.6, 0.55, 0.5),
    EyebrowType.ANGLED: BrowSpec(15, 3.0, 2.0, 0.7, 3.2),
}


def _brow_y(lay: FaceLayout) -> float:
    return lay.eye_y - lay.eye.h * 0.55 - lay.eye.brow_gap


def _draw_eyebrows(canvas: PixelCanvas, lay: FaceLayout, brow: EyebrowType, hair_color: HairColor) -> None:
    h_main, h_dark, _ = HAIR_PALETTE[hair_color]
    sp = BROW_SPECS[brow]
    main, dark = _dark(h_main, 0.82), _dark(h_dark, 0.9)
    by = _brow_y(lay)
    ox = AXIS - lay.eye_dx - 9.5
    for x in range(int(ox) - 1, int(ox + sp.length) + 2):
        s = (x + 0.5 - ox) / sp.length
        if s < 0 or s > 1:
            continue
        bump = max(0.0, 1 - ((s - sp.peak) / 0.55) ** 2)
        yc = by - sp.arch * bump + sp.tilt * (s - 0.5)
        th = sp.thick * (0.30 + 0.70 * min(1.0, s / 0.55)) * (1.0 if s < 0.92 else max(0.4, 1 - (s - 0.92) * 6))
        for y in range(int(yc - th) - 1, int(yc + th) + 2):
            d = abs(y + 0.5 - yc)
            if d > th / 2:
                continue
            tone = dark if (y + 0.5 - yc) > th * 0.15 else main
            if sp.hairy:
                if d > th / 2 - 0.8 and (x + y) % 5 == 0:
                    continue
                if (x * 5 + y * 3) % 7 == 0:
                    tone = dark if tone == main else main
            canvas.sym(x, y, tone)


# =========================================================================== #
# Saç
# =========================================================================== #
@dataclass(frozen=True)
class HairSpec:
    volume: float
    extra: float
    long_end: float
    side_cut: float
    sideburn_end: float
    hairline: float
    temple: float
    part: float
    texture: str
    flare: float = 0.0
    fade_start: float | None = None
    back: bool = False
    mohawk_w: float = 0.0
    bald_inner: bool = False
    bun: bool = False
    dome: float = 1.0


HAIR_SPECS: dict[HairStyle, HairSpec] = {
    HairStyle.BUZZ_CUT: HairSpec(5, 0.4, 14, 4.0, 12, 5.2, 2.4, 0.0, "buzz"),
    HairStyle.SHORT_CROP: HairSpec(8, 1.4, 18, 4.0, 16, 7.2, 2.0, 0.3, "straight"),
    HairStyle.SLICKED_BACK: HairSpec(10, 1.0, 18, 3.4, 14, 2.6, 4.5, 0.0, "slick"),
    HairStyle.SIDE_PART: HairSpec(9.5, 1.6, 20, 4.0, 16, 6.0, 2.5, 1.3, "straight"),
    HairStyle.QUIFF: HairSpec(17, 1.6, 18, 4.0, 16, 8.6, 2.0, -0.6, "slick", dome=0.85),
    HairStyle.CURLY_FADE: HairSpec(12, 2.0, 22, 3.2, 12, 8.8, 1.2, 0.0, "curly", fade_start=12.0),
    HairStyle.AFRO: HairSpec(20, 8.0, 30, 3.0, 22, 9.0, 1.0, 0.0, "curly"),
    HairStyle.WAVY_MEDIUM: HairSpec(10, 2.8, 42, 4.4, 36, 7.2, 3.0, 0.55, "wavy", flare=0.07, back=True),
    HairStyle.LONG_STRAIGHT: HairSpec(9, 2.4, 50, 3.6, 40, 7.0, 2.0, 0.4, "straight", flare=0.05, back=True),
    HairStyle.LONG_BUN: HairSpec(7, 1.2, 16, 3.6, 12, 6.0, 2.0, 0.2, "straight", bun=True),
    HairStyle.MOHAWK: HairSpec(13, 0.0, 16, 4.0, 12, 7.0, 0.0, 0.0, "slick", mohawk_w=8.0),
    HairStyle.UNDERCUT: HairSpec(15, 0.6, 22, 3.0, 12, 8.5, 2.0, 0.6, "slick", fade_start=5.0, dome=0.82),
    HairStyle.DREADLOCKS: HairSpec(10, 3.0, 52, 4.4, 40, 8.0, 2.5, 0.2, "locs", back=True),
    HairStyle.CORNROWS: HairSpec(6.5, 1.0, 16, 3.6, 12, 7.0, 1.5, 0.0, "rows"),
    HairStyle.BALDING: HairSpec(6, 1.4, 22, 3.6, 18, 9.0, 2.0, 0.0, "straight", bald_inner=True),
}


def _hair_hw(lay: FaceLayout, spec: HairSpec, y: int, back: bool) -> float | None:
    extra = spec.extra + (2.8 if back else 0.0)
    long_end = spec.long_end + (12 if back else 0)
    c = y - lay.top + 0.5
    ref = lay.hw(lay.top + 8) or 18.0
    hw_top = spec.mohawk_w if spec.mohawk_w else ref + extra

    if c < 0:
        u = -c / spec.volume
        if u > 1:
            return None
        if spec.mohawk_w:
            return hw_top * math.sqrt(max(0.0, 1 - u ** 6))
        return hw_top * spec.dome * math.sqrt(1 - u * u)
    if c > long_end:
        return None
    if spec.mohawk_w:
        return hw_top
    if c < 9:
        return hw_top * (spec.dome + (1 - spec.dome) * (c / 9))

    base = lay.hw(min(y, lay.bottom - 12)) or 16.0
    hw = base + extra + spec.flare * (c - 9)
    if back and c > 40:
        hw *= max(0.0, 1 - (c - 40) / 16)
    r = long_end - c
    if not back and r < 12:  # uçları yumuşak bitir
        hw *= 0.55 + 0.45 * (r / 12)
    return hw if hw > 1.0 else None


def _forehead_cut(lay: FaceLayout, spec: HairSpec, x: int, y: int) -> bool:
    fh = lay.hw(y)
    if fh is None:
        return False
    dx = x + 0.5 - AXIS
    c = y - lay.top + 0.5
    hl = spec.hairline + spec.part * dx * 0.35 + spec.temple * (abs(dx) / 20) ** 2
    if c < hl:
        return False
    sc = spec.side_cut if c <= spec.sideburn_end else 0.0
    return abs(dx) <= fh - sc


def _hair_idx(tex: str, x: int, y: int, dx: float, c: float) -> int:
    if tex == "straight":
        k = (x * 3 + y // 2) % 7
        return 1 if k == 0 else (3 if (k == 3 and dx < 10) else 2)
    if tex == "slick":
        k = (x * 2 - int(c * 0.8)) % 6
        return 1 if k == 0 else (3 if (k == 2 and dx < 12) else 2)
    if tex == "buzz":
        return 1 if (x + y) % 2 == 0 else 2
    if tex == "curly":  # kademeli sıralarda küçük kıvrım topakları
        off = 2.5 if (y // 5) % 2 else 0.0
        fx = (x + off) % 5 - 2.0
        fy = y % 5 - 2.0
        d = math.hypot(fx, fy)
        if d > 2.3:
            return 0
        if fx < 0.5 and fy < 0.5 and d < 2.0 and dx < 14:
            return 3
        return 1 if (d > 1.7 or (fx > 0.5 and fy > 0.5)) else 2
    if tex == "wavy":
        w = (x + round(2.6 * math.sin(y * 0.45))) % 6
        return 1 if w == 0 else (3 if (w in (1, 2) and dx < 6) else 2)
    if tex == "locs":
        g, seg = x % 6, (y // 4) % 3
        return 0 if g == 5 else (3 if (g == 1 and dx < 8) else (1 if (seg == 0 and g == 3) else 2))
    if tex == "rows":
        g = x % 5
        return 0 if g == 0 else (3 if g == 2 else 2)
    return 2


def _draw_hair(canvas: PixelCanvas, lay: FaceLayout, style: HairStyle, color: HairColor,
               skin: SkinTone, back: bool = False) -> None:
    spec = HAIR_SPECS.get(style)
    if spec is None or (back and not spec.back):
        return
    h_main, h_dark, h_hi = HAIR_PALETTE[color]
    ramp = [_dark(h_dark, 0.82), h_dark, h_main, h_hi]

    mask: set[tuple[int, int]] = set()
    scalp: set[tuple[int, int]] = set()
    inner = (lay.hw(lay.top + 8) or 18.0) + spec.extra - 9
    y0 = max(0, lay.top - math.ceil(spec.volume) - 1)
    y1 = min(GRID - 1, lay.top + int(spec.long_end + (12 if back else 0)) + 1)
    for y in range(y0, y1 + 1):
        hw = _hair_hw(lay, spec, y, back)
        if hw is None:
            continue
        c = y - lay.top + 0.5
        for x in range(GRID):
            adx = abs(x + 0.5 - AXIS)
            if adx > hw:
                continue
            if not back:
                if _forehead_cut(lay, spec, x, y):
                    continue
                if spec.bald_inner and c < 14 and adx < inner:
                    scalp.add((x, y))
                    continue
            mask.add((x, y))

    if spec.texture == "curly" and not back:  # kıvırcık siluet girintileri
        mask -= {(x, y) for (x, y) in mask if (x, y - 1) not in mask and ((x >> 1) * 7 + 3) % 5 == 0 and y < lay.top}

    if scalp:  # kel tepe derisi
        sramp = _skin_ramp(skin)
        for x, y in scalp:
            fh = lay.hw(y)
            dx = x + 0.5 - AXIS
            if fh is None or abs(dx) > fh:
                canvas.set(x, y, _pick(sramp, 0.62 - 0.45 * (dx / 22), x, y))

    if spec.mohawk_w:  # traş yanlar: hafif gölge
        for y in range(lay.top, lay.top + 16):
            fh = lay.hw(y)
            if fh is None:
                continue
            for x in range(GRID):
                if spec.mohawk_w < abs(x + 0.5 - AXIS) <= fh * 0.98 and (x + y) % 2 == 0:
                    canvas.set(x, y, _alpha(h_dark, 60))

    for x, y in sorted(mask, key=lambda p: (p[1], p[0])):
        dx = x + 0.5 - AXIS
        c = y - lay.top + 0.5

        if back:
            canvas.set(x, y, h_dark if (x + y) % 3 else _dark(h_dark, 0.8))
            continue

        if spec.fade_start is not None and c > spec.fade_start:  # fade geçişi
            if c < spec.fade_start + 4.4:
                if (x + y) % 2 == 0:
                    canvas.set(x, y, _alpha(h_dark, 170))
            elif c < spec.fade_start + 9 and (x + y) % 4 == 0:
                canvas.set(x, y, _alpha(h_dark, 110))
            continue

        idx = _hair_idx(spec.texture, x, y, dx, c)
        top_edge = (x, y - 1) not in mask
        bot_edge = (x, y + 1) not in mask
        if top_edge and spec.texture != "buzz":
            idx = 3 if dx < 14 else 2
        if bot_edge:
            idx = 0
        elif dx > 10 and (x + y) % 2 == 0:
            idx = max(0, idx - 1)
        canvas.set(x, y, ramp[idx])

    if style == HairStyle.SIDE_PART:  # ayrım çizgisi
        for y in range(lay.top - 8, lay.top + 7):
            px = int(AXIS - 9 + (y - lay.top) * 0.35)
            if (px, y) in mask:
                canvas.set(px, y, _dark(h_dark, 0.7))
                if (px + 1, y) in mask:
                    canvas.set(px + 1, y, h_hi)


def _draw_bun(canvas: PixelCanvas, lay: FaceLayout, color: HairColor) -> None:
    h_main, h_dark, h_hi = HAIR_PALETTE[color]
    ramp = [_dark(h_dark, 0.82), h_dark, h_main, h_hi]
    cx, cy, r = AXIS, lay.top - 12, 8.6
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(GRID):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d = math.hypot(dx, dy)
            if d > r:
                continue
            lum = _sphere_lum(dx / r, dy / r) + 0.08
            strand = (x * 2 + y) % 5
            if strand == 0:
                lum -= 0.18
            elif strand == 2 and dx < 0:
                lum += 0.10
            if dy > r * 0.62:  # topuz bağı
                canvas.set(x, y, _dark(h_dark, 0.7) if (x + y) % 2 == 0 else h_dark)
            else:
                canvas.set(x, y, _pick(ramp, lum, x, y))


# =========================================================================== #
# Ana çizim
# =========================================================================== #
def render_advanced_face(row: pd.Series, scale_size: int = 384, background: RGBA | None = None) -> Image.Image:
    a = resolve_attrs(row)
    lay = make_layout(a)
    age_level = 0 if a.age < 30 else (1 if a.age < 35 else 2)
    canvas = PixelCanvas(GRID)

    _draw_hair(canvas, lay, a.hair_style, a.hair_color, a.skin, back=True)
    _draw_body(canvas, lay, a.skin)
    _draw_ears(canvas, lay, a.skin)
    _draw_face_base(canvas, lay, a.skin)
    _draw_freckles(canvas, lay, a.skin, a.freckles, a.uid)
    _draw_blush(canvas, lay)
    _draw_age_lines(canvas, lay, a.skin, age_level)
    _draw_nose(canvas, lay, a.skin)
    _draw_mouth(canvas, lay, a.skin)
    _draw_beard(canvas, lay, a.beard, a.beard_color)
    _draw_eyes(canvas, lay, a.skin, a.eye_color, age_level)
    _draw_eyebrows(canvas, lay, a.brow, a.hair_color)
    if HAIR_SPECS.get(a.hair_style) and HAIR_SPECS[a.hair_style].bun:
        _draw_bun(canvas, lay, a.hair_color)
    _draw_hair(canvas, lay, a.hair_style, a.hair_color, a.skin)
    canvas.outline()

    return canvas.to_image(scale_size=scale_size, background=background)


# =========================================================================== #
# Toplu üretim
# =========================================================================== #
def make_contact_sheet(images: list[Image.Image], cols: int = 10, pad: int = 8,
                       bg: RGBA = (34, 38, 46, 255)) -> Image.Image | None:
    if not images:
        return None
    w, h = images[0].size
    rows = math.ceil(len(images) / cols)
    sheet = Image.new("RGBA", (cols * w + (cols + 1) * pad, rows * h + (rows + 1) * pad), bg)
    for i, img in enumerate(images):
        r, c = divmod(i, cols)
        sheet.alpha_composite(img, (pad + c * (w + pad), pad + r * (h + pad)))
    return sheet


def _render_job(job: tuple) -> str:
    idx, row_dict, uid, out_path, scale, background = job
    row = pd.Series(row_dict, name=idx)
    render_advanced_face(row, scale_size=scale, background=background).save(out_path, format="PNG")
    return out_path


def generate_faces_from_csv(
        csv_path: Path = INPUT_CSV,
        out_dir: Path = OUTPUT_DIR,
        limit: int | None = 50,
        scale_size: int = 384,
        background: RGBA | None = None,
        sheet: bool = True,
        sheet_cols: int = 10,
        workers: int = 1,
        save_dna: Path | None = None,
) -> None:
    df = pd.read_csv(csv_path, low_memory=False)
    out_dir.mkdir(parents=True, exist_ok=True)
    subset = df.head(limit) if limit else df

    if save_dna is not None:
        add_missing_attributes(subset).to_csv(save_dna, index=False)
        print(f"Fiziksel özellik tablosu kaydedildi: {Path(save_dna).resolve()}")

    has_uid = "UID" in subset.columns
    jobs = []
    for idx, row in subset.iterrows():
        uid_val = row["UID"] if has_uid and pd.notna(row["UID"]) else idx
        jobs.append((idx, row.to_dict(), uid_val, str(out_dir / f"{uid_val}.png"), scale_size, background))

    if workers > 1 and len(jobs) > 1:
        with ProcessPoolExecutor(max_workers=workers) as ex:
            paths = list(ex.map(_render_job, jobs, chunksize=8))
    else:
        paths = [_render_job(j) for j in jobs]

    if sheet:
        preview = [Image.open(p).convert("RGBA") for p in paths[:100]]
        sheet_img = make_contact_sheet(preview, cols=sheet_cols)
        if sheet_img is not None:
            sheet_img.save(out_dir / "_contact_sheet.png", format="PNG")

    print(f"{len(jobs)} oyuncu için yüz PNG'leri oluşturuldu: {out_dir.resolve()}")


def _parse_color(value: str | None) -> RGBA | None:
    if not value or value.lower() in ("none", "transparent"):
        return None
    v = value.lstrip("#")
    return int(v[0:2], 16), int(v[2:4], 16), int(v[4:6], 16), 255


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="CSV'den piksel-art oyuncu yüzleri üretir (96x96 grid)")
    ap.add_argument("--csv", type=Path, default=INPUT_CSV)
    ap.add_argument("--out", type=Path, default=OUTPUT_DIR)
    ap.add_argument("--limit", type=int, default=50, help="0 = tüm satırlar")
    ap.add_argument("--scale", type=int, default=384, help="çıktı boyutu (96'nın katı önerilir: 192, 288, 384, 480)")
    ap.add_argument("--bg", default=None, help="arka plan rengi, örn. #1d2330 (varsayılan: şeffaf)")
    ap.add_argument("--cols", type=int, default=10, help="contact sheet sütun sayısı")
    ap.add_argument("--workers", type=int, default=1, help="paralel işlem sayısı")
    ap.add_argument("--save-dna", type=Path, default=None, help="tüm fiziksel özellikleri CSV'ye yazar")
    ap.add_argument("--no-sheet", action="store_true")
    args = ap.parse_args()

    generate_faces_from_csv(
        csv_path=args.csv, out_dir=args.out, limit=args.limit or None, scale_size=args.scale,
        background=_parse_color(args.bg), sheet=not args.no_sheet, sheet_cols=args.cols,
        workers=args.workers, save_dna=args.save_dna,
    )