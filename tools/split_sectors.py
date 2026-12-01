import json
import math
from pathlib import Path

SOURCE = Path("game/data/scene_data_20mb.json")
OUTPUT = Path("game/data/sectors")
SIZE = 500.0

CATEGORIES = {
    "buildings": lambda x: x[1],
    "roads": lambda x: x[1],
    "sidewalks": lambda x: x[1],
    "paths": lambda x: x[1],
    "cycleways": lambda x: x[1],
    "crossings": lambda x: x[0],
    "crossing_points": lambda x: [x],
    "islands": lambda x: x,
    "signals": lambda x: [x],
    "green": lambda x: x,
}

def bounds(points):
    valid = []
    for p in points:
        if isinstance(p, (list, tuple)) and len(p) >= 2:
            try:
                valid.append((float(p[0]), float(p[1])))
            except (TypeError, ValueError):
                pass

    if not valid:
        return None

    xs = [p[0] for p in valid]
    zs = [p[1] for p in valid]
    return min(xs), min(zs), max(xs), max(zs)

def main():
    with SOURCE.open(encoding="utf-8") as f:
        data = json.load(f)

    OUTPUT.mkdir(parents=True, exist_ok=True)

    for old in OUTPUT.glob("sector_*.json"):
        old.unlink()

    sectors = {}

    def get_sector(sx, sz):
        key = (sx, sz)
        if key not in sectors:
            sectors[key] = {
                "version": data.get("version", 3),
                "origin": data.get("origin"),
                "sector_size": SIZE,
                "sector": [sx, sz],
                **{name: [] for name in CATEGORIES}
            }
        return sectors[key]

    totals = {name: 0 for name in CATEGORIES}
    skipped = 0

    print("Przypisywanie obiektów do wszystkich przecinanych sektorów...")

    for category, getter in CATEGORIES.items():
        for item in data.get(category, []):
            try:
                box = bounds(getter(item))
                if box is None:
                    skipped += 1
                    continue

                min_x, min_z, max_x, max_z = box

                sx0 = math.floor(min_x / SIZE)
                sx1 = math.floor(max_x / SIZE)
                sz0 = math.floor(min_z / SIZE)
                sz1 = math.floor(max_z / SIZE)

                for sx in range(sx0, sx1 + 1):
                    for sz in range(sz0, sz1 + 1):
                        get_sector(sx, sz)[category].append(item)

                totals[category] += 1

            except (TypeError, ValueError, IndexError, KeyError):
                skipped += 1

    index = {
        "version": 2,
        "sector_size": SIZE,
        "origin": data.get("origin"),
        "assignment": "bounding_box_intersection",
        "sectors": []
    }

    print("Zapisywanie plików...")
    for (sx, sz), content in sorted(sectors.items()):
        filename = f"sector_{sx}_{sz}.json"
        path = OUTPUT / filename

        with path.open("w", encoding="utf-8") as f:
            json.dump(content, f, separators=(",", ":"), ensure_ascii=False)

        counts = {
            name: len(content[name])
            for name in CATEGORIES
            if content[name]
        }

        index["sectors"].append({
            "id": f"{sx}_{sz}",
            "x": sx,
            "z": sz,
            "file": filename,
            "counts": counts
        })

    with (OUTPUT / "index.json").open("w", encoding="utf-8") as f:
        json.dump(index, f, separators=(",", ":"), ensure_ascii=False)

    total_size = sum(p.stat().st_size for p in OUTPUT.glob("*.json"))

    print("\n=== PODZIAŁ v2 ZAKOŃCZONY ===")
    print("Sektory:", len(sectors))
    print("Pominięte rekordy:", skipped)
    print("Obiekty źródłowe:")
    for name, count in totals.items():
        print(f"  {name}: {count}")
    print("Rozmiar z powtórzeniami na granicach:",
          round(total_size / 1024 / 1024, 2), "MB")
    print("Indeks:", OUTPUT / "index.json")

if __name__ == "__main__":
    main()
