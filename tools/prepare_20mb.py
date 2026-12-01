import json
import math
import re
from pathlib import Path

SOURCE = Path("generated/expanded/lodz_central.geojson")
OUTPUT = Path("game/data/scene_data_20mb.json")

LON0 = 19.455
LAT0 = 51.759

A = 6378137.0
E2 = 0.00669437999014
K0 = 0.9996
ZONE = 34
LON_ORIGIN = math.radians(ZONE * 6 - 183)
EP2 = E2 / (1 - E2)

ROAD_WIDTHS = {
    "motorway": 13, "trunk": 11, "primary": 10,
    "secondary": 8, "tertiary": 7,
    "residential": 6, "unclassified": 5,
    "living_street": 5, "service": 4,
    "pedestrian": 4, "secondary_link": 7,
    "tertiary_link": 6, "track": 3.5,
    "construction": 5
}

PATH_WIDTHS = {
    "footway": 1.8, "path": 1.5, "steps": 1.5,
    "cycleway": 2.0, "bridleway": 2.0
}

GREEN_TAGS = {
    "grass", "forest", "meadow", "recreation_ground",
    "park", "wood", "grassland", "scrub",
    "garden", "pitch"
}


def utm(lon, lat):
    lon = math.radians(lon)
    lat = math.radians(lat)
    n = A / math.sqrt(1 - E2 * math.sin(lat) ** 2)
    t = math.tan(lat) ** 2
    c = EP2 * math.cos(lat) ** 2
    aa = math.cos(lat) * (lon - LON_ORIGIN)

    m = A * (
        (1 - E2/4 - 3*E2**2/64 - 5*E2**3/256) * lat
        - (3*E2/8 + 3*E2**2/32 + 45*E2**3/1024) * math.sin(2*lat)
        + (15*E2**2/256 + 45*E2**3/1024) * math.sin(4*lat)
        - (35*E2**3/3072) * math.sin(6*lat)
    )

    east = K0 * n * (
        aa + (1-t+c)*aa**3/6
        + (5-18*t+t*t+72*c-58*EP2)*aa**5/120
    ) + 500000

    north = K0 * (
        m + n * math.tan(lat) * (
            aa**2/2
            + (5-t+9*c+4*c*c)*aa**4/24
            + (61-58*t+t*t+600*c-330*EP2)*aa**6/720
        )
    )
    return east, north


ORIGIN_E, ORIGIN_N = utm(LON0, LAT0)


def local_point(coord):
    e, n = utm(coord[0], coord[1])
    return [round(e - ORIGIN_E, 2), round(-(n - ORIGIN_N), 2)]


def polygons(geometry):
    if not geometry:
        return []
    kind = geometry.get("type")
    coords = geometry.get("coordinates", [])
    if kind == "Polygon":
        return [coords]
    if kind == "MultiPolygon":
        return coords
    return []


def lines(geometry):
    if not geometry:
        return []
    kind = geometry.get("type")
    coords = geometry.get("coordinates", [])
    if kind == "LineString":
        return [coords]
    if kind == "MultiLineString":
        return coords
    return []


def number(value):
    if value is None:
        return None
    match = re.search(r"-?\d+(?:[.,]\d+)?", str(value))
    if not match:
        return None
    try:
        return float(match.group().replace(",", "."))
    except ValueError:
        return None


def building_height(props):
    h = number(props.get("height"))
    if h is not None:
        if "ft" in str(props.get("height", "")).lower():
            h *= 0.3048
        return max(2.5, min(h, 150.0))

    levels = number(props.get("building:levels"))
    if levels is not None:
        return max(3.0, min(levels * 3.0, 150.0))

    defaults = {
        "apartments": 12, "residential": 9,
        "house": 7, "detached": 7,
        "commercial": 10, "retail": 7,
        "office": 15, "industrial": 8,
        "school": 9, "university": 12,
        "hospital": 15, "garage": 3,
        "garages": 3, "shed": 3, "hut": 3, "roof": 3
    }
    return defaults.get(str(props.get("building", "yes")), 7)


def road_width(props, highway):
    explicit = number(props.get("width"))
    if explicit is not None:
        return max(1.0, min(explicit, 40.0))
    lanes = number(props.get("lanes"))
    if lanes is not None:
        return max(3.0, min(lanes * 3.2, 30.0))
    return ROAD_WIDTHS.get(highway, 5.0)


def clean_ring(ring):
    result = []
    for point in ring:
        if len(point) >= 2:
            p = local_point(point)
            if not result or p != result[-1]:
                result.append(p)
    if len(result) > 1 and result[0] == result[-1]:
        result.pop()
    return result if len(result) >= 3 else []


def clean_line(line):
    result = []
    for point in line:
        if len(point) >= 2:
            p = local_point(point)
            if not result or p != result[-1]:
                result.append(p)
    return result if len(result) >= 2 else []


def main():
    print("Wczytywanie:", SOURCE)
    with SOURCE.open(encoding="utf-8") as f:
        data = json.load(f)

    buildings = []
    roads = []
    sidewalks = []
    paths = []
    cycleways = []
    crossings = []
    crossing_points = []
    islands = []
    signals = []
    green = []

    for feature in data.get("features", []):
        props = feature.get("properties") or {}
        geom = feature.get("geometry") or {}
        highway = str(props.get("highway", ""))

        # Budynki
        if "building" in props:
            height = round(building_height(props), 2)
            for polygon in polygons(geom):
                if polygon:
                    ring = clean_ring(polygon[0])
                    if ring:
                        buildings.append([height, ring])

        # Jezdnie samochodowe
        if highway in ROAD_WIDTHS:
            width = road_width(props, highway)
            for line in lines(geom):
                pts = clean_line(line)
                if len(pts) >= 2:
                    roads.append([
                        round(width, 2), pts, highway,
                        str(props.get("surface", "unknown")),
                        str(props.get("name", "")),
                        str(props.get("lit", "unknown")),
                        str(props.get("oneway", "unknown")),
                        str(props.get("bridge", "no")),
                        str(props.get("tunnel", "no")),
                        str(props.get("layer", "0"))
                    ])

        # Chodniki i drogi piesze
        if highway in PATH_WIDTHS:
            footway = str(props.get("footway", ""))
            surface = str(props.get("surface", "unknown"))
            width = number(props.get("width")) or PATH_WIDTHS[highway]

            for line in lines(geom):
                pts = clean_line(line)
                if len(pts) < 2:
                    continue

                if footway == "crossing" or props.get("crossing"):
                    crossings.append([
                        pts,
                        str(props.get("crossing:markings", "unknown")),
                        str(props.get("crossing:island", "no"))
                    ])
                elif footway == "traffic_island":
                    paths.append([1.5, pts, "island", surface])
                elif footway == "sidewalk":
                    sidewalks.append([round(width, 2), pts, surface])
                elif highway == "cycleway":
                    cycleways.append([round(width, 2), pts, surface])
                else:
                    paths.append([round(width, 2), pts, highway, surface])

        # Obiekty oznaczone bezpośrednio jako highway=crossing
        if highway == "crossing":
            for line in lines(geom):
                pts = clean_line(line)
                if len(pts) >= 2:
                    crossings.append([
                        pts,
                        str(props.get("crossing:markings", "unknown")),
                        str(props.get("crossing:island", "no"))
                    ])

            if geom.get("type") == "Point":
                crossing_points.append(local_point(geom["coordinates"]))

        # Punkty sygnalizacji
        if highway == "traffic_signals" and geom.get("type") == "Point":
            signals.append(local_point(geom["coordinates"]))

        # Wyspy dla pieszych jako geometrie powierzchniowe
        if props.get("footway") == "traffic_island":
            for polygon in polygons(geom):
                if polygon:
                    ring = clean_ring(polygon[0])
                    if ring:
                        islands.append(ring)

        # Zieleń
        green_value = (
            props.get("landuse")
            or props.get("natural")
            or props.get("leisure")
        )
        if green_value in GREEN_TAGS:
            for polygon in polygons(geom):
                if polygon:
                    ring = clean_ring(polygon[0])
                    if ring:
                        green.append(ring)

    result = {
        "version": 3,
        "origin": [LON0, LAT0],
        "buildings": buildings,
        "roads": roads,
        "sidewalks": sidewalks,
        "paths": paths,
        "cycleways": cycleways,
        "crossings": crossings,
        "crossing_points": crossing_points,
        "islands": islands,
        "signals": signals,
        "green": green
    }

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with OUTPUT.open("w", encoding="utf-8") as f:
        json.dump(result, f, separators=(",", ":"), ensure_ascii=False)

    print("\n=== DANE MIASTA v3 ===")
    for key in result:
        if isinstance(result[key], list):
            print(f"{key}: {len(result[key])}")
    print("Plik:", OUTPUT)
    print("Rozmiar:", round(OUTPUT.stat().st_size / 1024 / 1024, 2), "MB")


if __name__ == "__main__":
    main()
