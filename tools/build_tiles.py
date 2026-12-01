import subprocess
from pathlib import Path

SOURCE = Path("data/lodz_features.osm.pbf")
PBF_DIR = Path("data/tiles")
GEO_DIR = Path("generated/tiles")

PBF_DIR.mkdir(parents=True, exist_ok=True)
GEO_DIR.mkdir(parents=True, exist_ok=True)

# Granice obszaru pobranego wcześniej
SOUTH = 51.60
WEST = 19.30
NORTH = 51.90
EAST = 19.65

ROWS = 4
COLS = 4
TOTAL = ROWS * COLS

if not SOURCE.exists():
    raise SystemExit("Brak pliku źródłowego: " + str(SOURCE))

completed = 0

for row in range(ROWS):
    for col in range(COLS):
        number = row * COLS + col + 1

        south = SOUTH + (NORTH - SOUTH) * row / ROWS
        north = SOUTH + (NORTH - SOUTH) * (row + 1) / ROWS
        west = WEST + (EAST - WEST) * col / COLS
        east = WEST + (EAST - WEST) * (col + 1) / COLS

        pbf = PBF_DIR / f"tile_{number:02}.osm.pbf"
        geo = GEO_DIR / f"tile_{number:02}.geojson"

        print(f"\n[{number}/{TOTAL}] Kafelek {row+1}/{ROWS}, {col+1}/{COLS}")

        if not pbf.exists():
            command = [
                "osmium", "extract",
                "-b", f"{west},{south},{east},{north}",
                "-s", "complete_ways",
                str(SOURCE),
                "-o", str(pbf),
            ]
            subprocess.run(command, check=True)
        else:
            print("PBF już istnieje - pomijam wycinanie")

        if not geo.exists():
            command = [
                "osmium", "export",
                str(pbf),
                "-o", str(geo),
            ]
            subprocess.run(command, check=True)
        else:
            print("GeoJSON już istnieje - pomijam eksport")

        completed += 1
        print("Gotowy:", geo)

print(f"\nZAKOŃCZONO: {completed}/{TOTAL} kafelków")

for path in sorted(GEO_DIR.glob("*.geojson")):
    print(path.name, round(path.stat().st_size / 1024 / 1024, 2), "MB")
