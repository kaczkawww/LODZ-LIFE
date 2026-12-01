import urllib.request
import urllib.parse
import time
from pathlib import Path

BASE = Path("data/tiles")
BASE.mkdir(parents=True, exist_ok=True)

# Obszar Łodzi i okolic
S, W = 51.60, 19.30
N, E = 51.90, 19.65

ROWS = 4
COLS = 4

SERVERS = [
    "https://overpass.private.coffee/api/interpreter",
    "https://overpass-api.de/api/interpreter",
]

def download_tile(index, south, west, north, east):
    output = BASE / f"tile_{index:02d}.osm"

    if output.exists() and output.stat().st_size > 100:
        print(f"[{index}/16] Pomijam - już pobrano")
        return True

    query = f"""
    [out:xml][timeout:60];
    (
      way["highway"]({south},{west},{north},{east});
      way["building"]({south},{west},{north},{east});
    );
    out body;
    >;
    out skel qt;
    """

    for server in SERVERS:
        try:
            print(f"[{index}/16] Pobieram fragment...")
            request = urllib.request.Request(
                server,
                data=urllib.parse.urlencode({"data": query}).encode(),
                headers={"User-Agent": "LODZ-LIFE/1.0"}
            )

            with urllib.request.urlopen(request, timeout=100) as response:
                data = response.read()

            if b"<osm" not in data[:500]:
                raise ValueError("Nieprawidłowa odpowiedź OSM")

            temporary = output.with_suffix(".tmp")
            temporary.write_bytes(data)
            temporary.replace(output)

            print(f"    OK: {len(data)/1024:.1f} KB")
            return True

        except Exception as error:
            print("    Błąd:", error)
            time.sleep(8)

    return False

completed = 0

for row in range(ROWS):
    for col in range(COLS):
        index = row * COLS + col + 1

        south = S + (N-S) * row / ROWS
        north = S + (N-S) * (row+1) / ROWS
        west = W + (E-W) * col / COLS
        east = W + (E-W) * (col+1) / COLS

        if download_tile(index, south, west, north, east):
            completed += 1
        else:
            print("Fragment nieudany. Możesz wznowić później.")

        time.sleep(5)

print()
print(f"Zakończono: {completed}/16 fragmentów")
print("Pliki znajdują się w:", BASE)
