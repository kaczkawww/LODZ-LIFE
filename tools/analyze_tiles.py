import json
import gc
from pathlib import Path
from collections import Counter

folder = Path("generated/tiles")

total = Counter()
heights = 0
levels = 0
building_types = Counter()
road_types = Counter()
examples = []

for path in sorted(folder.glob("tile_*.geojson")):
    print(f"\nAnalizuję {path.name}...")

    with path.open(encoding="utf-8") as f:
        data = json.load(f)

    features = data.get("features", [])
    local = Counter()

    for feature in features:
        props = feature.get("properties") or {}
        geom = feature.get("geometry") or {}
        kind = geom.get("type", "unknown")

        local["obiekty"] += 1
        local[kind] += 1

        if "building" in props:
            local["budynki"] += 1
            building_types[str(props["building"])] += 1

            if props.get("height"):
                heights += 1
            if props.get("building:levels"):
                levels += 1

            if len(examples) < 8:
                examples.append({
                    "building": props.get("building"),
                    "height": props.get("height"),
                    "levels": props.get("building:levels"),
                })

        if "highway" in props:
            local["drogi"] += 1
            road_types[str(props["highway"])] += 1

    total.update(local)

    print("Obiekty:", local["obiekty"])
    print("Budynki:", local["budynki"])
    print("Drogi:", local["drogi"])

    del data, features
    gc.collect()

print("\n========== PODSUMOWANIE ==========")
print("Wszystkie obiekty:", total["obiekty"])
print("Budynki:", total["budynki"])
print("Drogi:", total["drogi"])
print("Budynki z height:", heights)
print("Budynki z building:levels:", levels)

print("\nNajczęstsze typy budynków:")
for name, count in building_types.most_common(12):
    print(name, count)

print("\nNajczęstsze rodzaje dróg:")
for name, count in road_types.most_common(12):
    print(name, count)

print("\nPrzykładowe dane budynków:")
for item in examples:
    print(item)
