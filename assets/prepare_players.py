"""Kulüplere verilecek oyuncuları `player_dataset.csv` içinden seçer.

Çalıştırma (repo kökünden):
    python assets/prepare_players.py

Girdiler:
    assets/player_dataset.csv
    assets/data/nations.json
    assets/data/leagues.json
    assets/data/teams.json

Çıktılar:
    assets/ready_players_csv/players_for_clubs.csv   (incelenebilir tam tablo)
    assets/data/players_seed.json                   (runtime seed, sadece seçilenler)

Seçim özeti:
    * CSV'deki 79.770 oyuncudan milliyeti eşlenemeyen 123 tanesi çıkarılır.
    * Yaş 16-40 aralığına çekilir.
    * Overall -> CA (57-96), Potential -> PA (57-99) lineer map edilir.
    * Her kulüp için 3 GK + 8 DEF + 8 MID + 6 FWD = 25 oyuncu seçilir.
    * Seçim; CA'nın kulüp hedefine yakınlığı, yerli oyuncu tercihi ve yaş
      uygunluğuna göre ağırlıklı rastgele yapılır. Sabit seed sayesinde
      tekrar üretilebilir.
    * Aynı oyuncu iki kulübe verilmez.
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pandas as pd

BASE_DIR = Path(__file__).resolve().parent
CSV_PATH = BASE_DIR / "player_dataset.csv"
NATIONS_PATH = BASE_DIR / "data" / "nations.json"
LEAGUES_PATH = BASE_DIR / "data" / "leagues.json"
TEAMS_PATH = BASE_DIR / "data" / "teams.json"

OUT_CSV = BASE_DIR / "ready_players_csv" / "players_for_clubs.csv"
OUT_JSON = BASE_DIR / "data" / "players_seed.json"

SQUAD: dict[str, int] = {"GK": 3, "DEF": 8, "MID": 8, "FWD": 6}
SEED = 42
# Üst kulüpler daha uluslararası, alt kulüpler daha yerli kadro kursun.
DOMESTIC_WEIGHT_MIN = 2.0
DOMESTIC_WEIGHT_MAX = 10.0
CA_TARGET_STD = 2.5
CA_WINDOW = 10.0
CA_WINDOW_WIDE = 18.0
# Kulüp itibarı 57..96 iken hedef CA 60..85 aralığına yayılsın.
CLUB_CA_SPAN = 25.0 / 39.0


def primary_position(pos: str | float | None) -> tuple[str, str]:
    """FM tarzı Positions_Desc'i (ör. 'D/WB L', 'DM/M C') tek ana pozisyona çevirir."""
    p = str(pos or "M C").strip().upper()
    if p.startswith("GK"):
        return "GK", "GK"

    first = p.split("/")[0].strip()
    tail = p.replace("/", " ").split()[-1] if p else "C"

    has_l = "L" in tail
    has_r = "R" in tail
    if has_l and has_r:
        side = "C"
    elif has_l:
        side = "L"
    elif has_r:
        side = "R"
    else:
        side = "C"

    if first.startswith("WB"):
        base = "D"
    elif first.startswith("DM"):
        base = "DM"
    elif first.startswith("D"):
        base = "D"
    elif first.startswith("AM"):
        base = "AM"
    elif first.startswith("M"):
        base = "M"
    elif first.startswith("S"):
        base = "S"
    else:
        base = "M"

    if base == "S":
        return "ST", "FWD"
    if base == "DM":
        return "DMC", "MID"

    mapping = {
        "D": ({"L": "DL", "R": "DR", "C": "DC"}, "DEF"),
        "M": ({"L": "ML", "R": "MR", "C": "MC"}, "MID"),
        "AM": ({"L": "AML", "R": "AMR", "C": "AMC"}, "FWD"),
    }
    if base in mapping:
        positions, group = mapping[base]
        return positions[side], group
    return "MC", "MID"


def age_weight(age: int) -> float:
    if 18 <= age <= 30:
        return 1.0
    if age in (16, 17):
        return 0.75
    if age in (31, 32, 33):
        return 0.85
    return 0.65


def map_scale(values: pd.Series, target_min: int, target_max: int) -> np.ndarray:
    lo = float(values.min())
    hi = float(values.max())
    if hi == lo:
        return np.full(len(values), target_min, dtype=int)
    scaled = target_min + (values.to_numpy(dtype=float) - lo) / (hi - lo) * (target_max - target_min)
    return np.clip(np.round(scaled), target_min, target_max).astype(int)


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> None:
    nations = {int(item["id"]): str(item["name"]) for item in load_json(NATIONS_PATH)}
    leagues = load_json(LEAGUES_PATH)
    teams = load_json(TEAMS_PATH)

    team_reputation = {str(team["name"]): int(team["reputation"]) for team in teams}

    club_country: dict[str, str] = {}
    for league in leagues:
        for team_name in league["teams"]:
            club_country[str(team_name)] = str(league["nationality"])

    missing_teams = [name for name in club_country if name not in team_reputation]
    if missing_teams:
        print(f"[uyarı] teams.json'da olmayan kulüpler: {missing_teams}")

    df = pd.read_csv(CSV_PATH, low_memory=False)
    raw_count = len(df)

    df["Nationality"] = df["NationID"].map(nations)
    unknown_nation = df["Nationality"].isna()
    unknown_rows = int(unknown_nation.sum())
    df = df[~unknown_nation].copy()
    df = df.reset_index(drop=True)
    df["row_id"] = np.arange(len(df))

    df["Age"] = df["Age"].clip(16, 40).astype(int)
    df["Positions_Desc"] = df["Positions_Desc"].fillna("M C")

    mapped_positions = df["Positions_Desc"].map(primary_position)
    df["Primary_Position"] = [item[0] for item in mapped_positions]
    df["Position_Group"] = [item[1] for item in mapped_positions]

    df["CA"] = map_scale(df["Overall"], 57, 96)
    df["PA"] = map_scale(df["Potential"], 57, 99)
    df["PA"] = np.maximum(df["PA"], df["CA"])
    df["Age_Weight"] = df["Age"].map(age_weight).astype(float)

    groups: dict[str, pd.DataFrame] = {
        group: df[df["Position_Group"] == group].reset_index(drop=True).copy()
        for group in SQUAD
    }
    taken: dict[str, np.ndarray] = {
        group: np.zeros(len(groups[group]), dtype=bool) for group in SQUAD
    }

    clubs = sorted(
        club_country.items(),
        key=lambda item: team_reputation.get(item[0], 60),
        reverse=True,
    )

    rng = np.random.default_rng(SEED)
    selected_rows: list[dict[str, object]] = []

    for club, country in clubs:
        reputation = team_reputation.get(club, 60)
        club_power = min(96.0, max(57.0, float(reputation)))
        target_ca = 60.0 + (club_power - 57.0) * CLUB_CA_SPAN
        tier = (club_power - 57.0) / 39.0
        domestic_weight = DOMESTIC_WEIGHT_MIN + (1.0 - tier) * (
            DOMESTIC_WEIGHT_MAX - DOMESTIC_WEIGHT_MIN
        )

        for group, count in SQUAD.items():
            sub = groups[group]
            available = ~taken[group]
            ca_values = sub["CA"].to_numpy(dtype=float)

            candidate = available & (np.abs(ca_values - target_ca) <= CA_WINDOW)
            if int(candidate.sum()) < count:
                candidate = available & (np.abs(ca_values - target_ca) <= CA_WINDOW_WIDE)
            if int(candidate.sum()) < count:
                candidate = available

            candidate_positions = np.flatnonzero(candidate)
            if len(candidate_positions) < count:
                raise RuntimeError(
                    f"{club} için yeterli {group} yok: {len(candidate_positions)} < {count}"
                )

            ca = ca_values[candidate_positions]
            nationalities = sub["Nationality"].to_numpy()[candidate_positions]
            weights = np.exp(-0.5 * ((ca - target_ca) / CA_TARGET_STD) ** 2)
            weights *= sub["Age_Weight"].to_numpy(dtype=float)[candidate_positions]
            weights *= np.where(nationalities == country, domestic_weight, 1.0)
            weights = np.clip(weights, 1e-9, None)
            probabilities = weights / weights.sum()

            chosen = rng.choice(
                candidate_positions, size=count, replace=False, p=probabilities
            )
            taken[group][chosen] = True

            for local_index in chosen:
                row = sub.iloc[int(local_index)]
                selected_rows.append(
                    {
                        "row_id": int(row["row_id"]),
                        "club": club,
                        "club_country": country,
                        "group": group,
                    }
                )

    selection = pd.DataFrame(selected_rows)
    selection = selection.merge(df, on="row_id", how="left", validate="one_to_one")
    selection = selection.sort_values(
        ["club", "group", "CA"], ascending=[True, True, False]
    ).reset_index(drop=True)

    # --- Doğrulamalar -------------------------------------------------------
    expected_total = len(clubs) * sum(SQUAD.values())
    if len(selection) != expected_total:
        raise RuntimeError(f"Seçilen oyuncu sayısı {len(selection)} != {expected_total}")
    if selection["UID"].duplicated().any():
        raise RuntimeError("Aynı UID birden fazla kulübe atanmış")
    if selection["club"].nunique() != len(clubs):
        raise RuntimeError("Bazı kulüplere oyuncu atanmamış")

    per_club = selection.groupby("club").size()
    if not (per_club == sum(SQUAD.values())).all():
        raise RuntimeError("Bazı kulüplerin kadrosu 25 değil")

    per_group = selection.groupby(["club", "group"]).size().unstack(fill_value=0)
    for group, count in SQUAD.items():
        if group not in per_group.columns or not (per_group[group] == count).all():
            raise RuntimeError(f"Bazı kulüplerde {group} sayısı {count} değil")

    # --- CSV çıktısı --------------------------------------------------------
    OUT_CSV.parent.mkdir(parents=True, exist_ok=True)
    csv_columns = [
        "UID",
        "Assigned_Club",
        "Assigned_Club_Country",
        "Player_Name",
        "NationID",
        "Nationality",
        "Age",
        "Positions_Desc",
        "Primary_Position",
        "Position_Group",
        "CA",
        "PA",
        "Overall",
        "Potential",
        "Attacking_Score",
        "Defensive_Score",
        "Physical_Score",
        "Goalkeeping_Score",
        "Value_Index",
        "Wage",
        "Market_Value",
        "Skin_Tone",
        "Face_Type",
        "Eye_Shape",
        "Eyebrow_Type",
        "Hair_Style",
        "Hair_Color",
        "Beard_Type",
        "Beard_Color",
        "Chin_Type",
        "Face_Build",
        "Eye_Spacing",
        "Nose_Type",
        "Mouth_Type",
        "Ear_Type",
        "Body_Build",
        "Freckles",
        "Mole",
        "Scar",
        "Eye_Color",
    ]
    csv_out = selection.rename(
        columns={
            "club": "Assigned_Club",
            "club_country": "Assigned_Club_Country",
        }
    )
    # CSV'de tekrar eden/teknik kolonları çıkar.
    csv_out = csv_out.drop(columns=["row_id", "group"], errors="ignore")
    csv_out = csv_out[[column for column in csv_columns if column in csv_out.columns]]
    csv_out.to_csv(OUT_CSV, index=False, encoding="utf-8-sig")

    # --- Runtime JSON -------------------------------------------------------
    def face_record(row: pd.Series) -> dict[str, object]:
        return {
            "uid": int(row["UID"]),
            "name": str(row["Player_Name"]),
            "age": int(row["Age"]),
            "nationId": int(row["NationID"]),
            "nationality": str(row["Nationality"]),
            "club": str(row["club"]),
            "position": str(row["Primary_Position"]),
            "positionsDesc": str(row["Positions_Desc"]),
            "ca": int(row["CA"]),
            "pa": int(row["PA"]),
            "attack": float(row["Attacking_Score"]),
            "defense": float(row["Defensive_Score"]),
            "physical": float(row["Physical_Score"]),
            "goalkeeping": float(row["Goalkeeping_Score"]),
            "skinTone": str(row["Skin_Tone"]),
            "faceType": str(row["Face_Type"]),
            "eyeShape": str(row["Eye_Shape"]),
            "eyebrowType": str(row["Eyebrow_Type"]),
            "hairStyle": str(row["Hair_Style"]),
            "hairColor": str(row["Hair_Color"]),
            "beardType": str(row["Beard_Type"]),
            "beardColor": str(row["Beard_Color"]),
            "chinType": str(row["Chin_Type"]),
            "faceBuild": str(row["Face_Build"]),
            "eyeSpacing": str(row["Eye_Spacing"]),
            "noseType": str(row["Nose_Type"]),
            "mouthType": str(row["Mouth_Type"]),
            "earType": str(row["Ear_Type"]),
            "bodyBuild": str(row["Body_Build"]),
            "freckles": str(row["Freckles"]),
            "mole": str(row["Mole"]),
            "scar": str(row["Scar"]),
            "eyeColor": str(row["Eye_Color"]),
        }

    records = [face_record(row) for _, row in selection.iterrows()]
    OUT_JSON.write_text(
        json.dumps(records, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )

    # --- Özet ---------------------------------------------------------------
    domestic_share = float((selection["club_country"] == selection["Nationality"]).mean())
    print("=" * 64)
    print("Hazırlık tamam")
    print(f"CSV satırı            : {raw_count}")
    print(f"Milliyeti eşlenemeyen : {unknown_rows}")
    print(f"Kullanılabilir havuz  : {len(df)}")
    print(f"Kulüp sayısı          : {len(clubs)}")
    print(f"Seçilen oyuncu        : {len(selection)}")
    print(f"Kullanılmayan         : {len(df) - len(selection)}")
    print(f"Yerli oyuncu oranı    : {domestic_share:.1%}")
    print(f"CA aralığı            : {selection['CA'].min()} - {selection['CA'].max()} (ort. {selection['CA'].mean():.1f})")
    print("Pozisyon dağılımı     : " + ", ".join(
        f"{group}={int((selection['group'] == group).sum())}" for group in SQUAD
    ))
    print(f"CSV çıktısı           : {OUT_CSV} ({OUT_CSV.stat().st_size / 1024:.0f} KB)")
    print(f"JSON seed             : {OUT_JSON} ({OUT_JSON.stat().st_size / 1024:.0f} KB)")
    print("=" * 64)

    league_means = (
        selection.groupby("club_country")["CA"].agg(["count", "mean", "min", "max"]).sort_values("mean", ascending=False)
    )
    print(league_means.to_string(float_format=lambda value: f"{value:.1f}"))

    club_means = selection.groupby("club")["CA"].mean().sort_values(ascending=False)
    print("\nEn güçlü 10 kulüp (ortalama CA):")
    print(club_means.head(10).to_string(float_format=lambda value: f"{value:.1f}"))
    print("\nEn zayıf 10 kulüp (ortalama CA):")
    print(club_means.tail(10).to_string(float_format=lambda value: f"{value:.1f}"))


if __name__ == "__main__":
    main()
