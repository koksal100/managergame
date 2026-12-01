"""Dart yüz portu için Python referans çıktısı üretir.

`assets/data/players_seed.json` içinden yayılmış bir örneklem seçer,
`drawFaces.render_advanced_face` ile 96x96 yüz çizer ve ham RGBA baytlarını

    test/fixtures/faces/<uid>.rgba

olarak kaydeder. Dart testi aynı oyuncuları kendi portuyla çizip bu dosyalarla
piksel piksel karşılaştırır.

Çalıştırma (repo kökünden):
    python assets/generate_face_references.py
"""

from __future__ import annotations

import json
from pathlib import Path

import pandas as pd

from drawFaces import GRID, render_advanced_face

BASE_DIR = Path(__file__).resolve().parent
SEED_JSON = BASE_DIR / "data" / "players_seed.json"
OUT_DIR = BASE_DIR.parent / "test" / "fixtures" / "faces"
SAMPLE_SIZE = 40

COLUMNS = {
    "uid": "UID",
    "age": "Age",
    "skinTone": "Skin_Tone",
    "faceType": "Face_Type",
    "chinType": "Chin_Type",
    "faceBuild": "Face_Build",
    "eyeShape": "Eye_Shape",
    "eyeSpacing": "Eye_Spacing",
    "eyebrowType": "Eyebrow_Type",
    "noseType": "Nose_Type",
    "mouthType": "Mouth_Type",
    "earType": "Ear_Type",
    "hairStyle": "Hair_Style",
    "hairColor": "Hair_Color",
    "beardType": "Beard_Type",
    "beardColor": "Beard_Color",
    "bodyBuild": "Body_Build",
    "freckles": "Freckles",
    "eyeColor": "Eye_Color",
}


def main() -> None:
    records = json.loads(SEED_JSON.read_text(encoding="utf-8"))
    step = max(1, len(records) // SAMPLE_SIZE)
    sample = records[::step][:SAMPLE_SIZE]

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for old in OUT_DIR.glob("*.rgba"):
        old.unlink()

    manifest = []
    for record in sample:
        row = {column: record[key] for key, column in COLUMNS.items()}
        image = render_advanced_face(pd.Series(row), scale_size=GRID)
        raw = image.tobytes()

        uid = int(record["uid"])
        (OUT_DIR / f"{uid}.rgba").write_bytes(raw)
        image.save(OUT_DIR / f"{uid}.png")
        manifest.append({"uid": uid, "bytes": len(raw)})

    (OUT_DIR / "manifest.json").write_text(
        json.dumps(manifest, indent=2), encoding="utf-8"
    )
    print(f"{len(sample)} referans yüz üretildi: {OUT_DIR}")


if __name__ == "__main__":
    main()
