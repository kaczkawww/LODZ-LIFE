extends Node3D

const SECTOR_DIR = "res://data/sectors"
const SECTOR_SIZE = 500.0
const LOAD_RADIUS = 1
const UPDATE_INTERVAL = 0.5

const ROAD_Y = 0.04
const SIDEWALK_Y = 0.065
const PATH_Y = 0.06
const CROSSING_Y = 0.075

var building_material: StandardMaterial3D
var green_material: StandardMaterial3D
var ground_material: StandardMaterial3D
var materials = {}

var player: CharacterBody3D
var city_root: Node3D
var current_center = Vector2i(999999, 999999)
var update_timer = 0.0


func _ready():
    print("LODZ LIFE: dynamiczny loader sektorow")

    player = get_parent().find_child("Player", true, false)

    if player == null:
        push_error("Nie znaleziono Player w scenie")
        return

    _create_materials()
    _create_ground()
    _refresh_city(true)

func _process(delta):
    update_timer += delta

    if update_timer < UPDATE_INTERVAL:
        return

        update_timer = 0.0

        if player == null:
            return

            var new_center = Vector2i(
            floori(player.global_position.x / SECTOR_SIZE),
            floori(player.global_position.z / SECTOR_SIZE)
            )

            if new_center != current_center:
                _refresh_city(false)


func _material(color: Color, roughness_value := 0.95) -> StandardMaterial3D:
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = roughness_value
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    return mat


func _create_materials():
    building_material = _material(Color(0.67, 0.62, 0.53))
    green_material = _material(Color(0.17, 0.36, 0.17))
    ground_material = _material(Color(0.35, 0.39, 0.32))

    materials = {
    "asphalt": _material(Color(0.105, 0.11, 0.12)),
    "paving": _material(Color(0.48, 0.46, 0.40)),
    "concrete": _material(Color(0.57, 0.56, 0.52)),
    "gravel": _material(Color(0.39, 0.36, 0.30)),
    "grass": _material(Color(0.25, 0.39, 0.20)),
    "wood": _material(Color(0.40, 0.28, 0.16)),
    "sidewalk": _material(Color(0.56, 0.54, 0.49)),
    "crossing": _material(Color(0.92, 0.92, 0.87))
    }


func _surface_key(surface: String) -> String:
    if surface == "asphalt":
        return "asphalt"
    if surface in ["paving_stones", "sett", "brick", "pebblestone"]:
        return "paving"
    if surface in ["concrete", "concrete:plates"]:
        return "concrete"
    if surface in ["gravel", "fine_gravel", "compacted", "ground", "dirt", "unpaved"]:
        return "gravel"
    if surface in ["grass", "grass_paver"]:
        return "grass"
    if surface == "wood":
        return "wood"
    return "concrete"


func _new_tool() -> SurfaceTool:
    var tool = SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    return tool


func _get_tool(collection: Dictionary, key: String) -> SurfaceTool:
    if not collection.has(key):
        collection[key] = _new_tool()
    return collection[key]


func _create_ground():
    var plane = PlaneMesh.new()
    plane.size = Vector2(30000, 30000)

    var instance = MeshInstance3D.new()
    instance.name = "Ground"
    instance.mesh = plane
    instance.material_override = ground_material
    instance.position.y = -0.15
    add_child(instance)

    var body = StaticBody3D.new()
    body.name = "GroundCollision"

    var shape = CollisionShape3D.new()
    var box = BoxShape3D.new()
    box.size = Vector3(30000, 0.2, 30000)

    shape.shape = box
    shape.position.y = -0.15
    body.add_child(shape)
    add_child(body)


func _append_unique(target: Array, seen: Dictionary, source: Array):
    for item in source:
        var key = JSON.stringify(item)

        if seen.has(key):
            continue

            seen[key] = true
            target.append(item)


func _refresh_city(force: bool):
    var new_center = Vector2i(
    floori(player.global_position.x / SECTOR_SIZE),
    floori(player.global_position.z / SECTOR_SIZE)
    )

    if not force and new_center == current_center:
        return

        current_center = new_center

        if city_root != null:
            remove_child(city_root)
            city_root.free()

            city_root = Node3D.new()
            city_root.name = "ActiveCity"
            add_child(city_root)

            var data = {
            "buildings": [],
            "roads": [],
            "sidewalks": [],
            "paths": [],
            "cycleways": [],
            "crossings": [],
            "crossing_points": [],
            "islands": [],
            "signals": [],
            "green": []
            }

            var seen = {}

            for category_name in data.keys():
                seen[category_name] = {}

                var loaded_count = 0

                for sx in range(current_center.x - LOAD_RADIUS, current_center.x + LOAD_RADIUS + 1):
                    for sz in range(current_center.y - LOAD_RADIUS, current_center.y + LOAD_RADIUS + 1):
                        var path = "%s/sector_%d_%d.json" % [SECTOR_DIR, sx, sz]

                        if not FileAccess.file_exists(path):
                            continue

                            var file = FileAccess.open(path, FileAccess.READ)

                            if file == null:
                                push_warning("Nie mozna otworzyc: " + path)
                                continue

                                var parsed = JSON.parse_string(file.get_as_text())
                                file.close()

                                if typeof(parsed) != TYPE_DICTIONARY:
                                    push_warning("Nieprawidlowy sektor: " + path)
                                    continue

                                    for sector_category in data.keys():
                                        var source = parsed.get(sector_category, [])

                                        if source is Array:
                                            _append_unique(data[sector_category], seen[sector_category], source)

                                            loaded_count += 1

                                            print("")
                                            print("========== LODZ LIFE ==========")
                                            print("Sektor centralny: ", current_center)
                                            print("Zaladowane pliki: ", loaded_count)
                                            print("Budynki: ", data["buildings"].size())
                                            print("Drogi: ", data["roads"].size())
                                            print("Chodniki: ", data["sidewalks"].size())
                                            print("Sciezki: ", data["paths"].size())
                                            print("Zielone tereny: ", data["green"].size())

                                            _build_city(data)

                                            print("=== SEKTORY GOTOWE ===")


func _build_city(data: Dictionary):
    var building_tool = _new_tool()
    var green_tool = _new_tool()
    var crossing_tool = _new_tool()

    var road_tools = {}
    var sidewalk_tools = {}
    var path_tools = {}
    var cycle_tools = {}

    # BUDYNKI
    for building in data["buildings"]:
        if building.size() < 2:
            continue

        var height = clampf(float(building[0]), 2.5, 150.0)
        var points = _to_points(building[1])

        if points.size() < 3:
            continue

        var triangles = Geometry2D.triangulate_polygon(points)

        for tri_index in range(0, triangles.size(), 3):
            var a = points[triangles[tri_index]]
            var b = points[triangles[tri_index + 1]]
            var c = points[triangles[tri_index + 2]]

            _triangle(
                building_tool,
                Vector3(a.x, height, a.y),
                Vector3(b.x, height, b.y),
                Vector3(c.x, height, c.y)
            )

        for wall_index in range(points.size()):
            var wall_a = points[wall_index]
            var wall_b = points[(wall_index + 1) % points.size()]

            var a0 = Vector3(wall_a.x, 0.08, wall_a.y)
            var b0 = Vector3(wall_b.x, 0.08, wall_b.y)
            var a1 = Vector3(wall_a.x, height, wall_a.y)
            var b1 = Vector3(wall_b.x, height, wall_b.y)

            _triangle(building_tool, a0, b0, b1)
            _triangle(building_tool, a0, b1, a1)

    # JEZDNIE
    for road in data["roads"]:
        if road.size() < 4:
            continue

        var road_width = clampf(float(road[0]), 1.0, 40.0)
        var road_key = _surface_key(str(road[3]))
        var road_tool = _get_tool(road_tools, road_key)
        _add_polyline(road_tool, road[1], road_width, ROAD_Y)

    # CHODNIKI
    for sidewalk in data["sidewalks"]:
        if sidewalk.size() < 3:
            continue

        var sidewalk_width = clampf(float(sidewalk[0]), 0.8, 6.0)
        var sidewalk_key = _surface_key(str(sidewalk[2]))
        var sidewalk_tool = _get_tool(sidewalk_tools, sidewalk_key)
        _add_polyline(sidewalk_tool, sidewalk[1], sidewalk_width, SIDEWALK_Y)

    # SCIEZKI
    for path in data["paths"]:
        if path.size() < 4:
            continue

        var path_width = clampf(float(path[0]), 0.8, 6.0)
        var path_key = _surface_key(str(path[3]))
        var path_tool = _get_tool(path_tools, path_key)
        _add_polyline(path_tool, path[1], path_width, PATH_Y)

    # DROGI ROWEROWE
    for cycleway in data["cycleways"]:
        if cycleway.size() < 3:
            continue

        var cycle_width = clampf(float(cycleway[0]), 1.0, 6.0)
        var cycle_key = _surface_key(str(cycleway[2]))
        var cycle_tool = _get_tool(cycle_tools, cycle_key)
        _add_polyline(cycle_tool, cycleway[1], cycle_width, PATH_Y + 0.01)

    # PRZEJSCIA
    for crossing in data["crossings"]:
        if crossing.size() > 0:
            _add_zebra(crossing_tool, crossing[0])

    # TERENY ZIELONE
    for green_polygon in data["green"]:
        var green_points = _to_points(green_polygon)

        if green_points.size() < 3:
            continue

        var green_triangles = Geometry2D.triangulate_polygon(green_points)

        for green_index in range(0, green_triangles.size(), 3):
            var green_a = green_points[green_triangles[green_index]]
            var green_b = green_points[green_triangles[green_index + 1]]
            var green_c = green_points[green_triangles[green_index + 2]]

            _triangle(
                green_tool,
                Vector3(green_a.x, 0.015, green_a.y),
                Vector3(green_b.x, 0.015, green_b.y),
                Vector3(green_c.x, 0.015, green_c.y)
            )

    _add_mesh("Buildings", building_tool, building_material)
    _add_mesh("GreenAreas", green_tool, green_material)

    _finish_tools(road_tools, "Road_")
    _finish_tools(sidewalk_tools, "Sidewalk_")
    _finish_tools(path_tools, "Path_")
    _finish_tools(cycle_tools, "Cycleway_")

    _add_mesh("Crosswalks", crossing_tool, materials["crossing"])

    _build_islands(data["islands"])
    _build_signals(data["signals"])

func _to_points(raw: Array) -> PackedVector2Array:
    var result = PackedVector2Array()

    for point_data in raw:
        if point_data is Array and point_data.size() >= 2:
            result.append(Vector2(float(point_data[0]), float(point_data[1])))

    return result


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3):
    tool.add_vertex(a)
    tool.add_vertex(b)
    tool.add_vertex(c)


func _add_polyline(tool: SurfaceTool, raw_points: Array, width: float, y: float):
    var points = _to_points(raw_points)

    if points.size() < 2:
        return

    var half = width * 0.5
    var left = []
    var right = []

    for point_index in range(points.size()):
        var direction: Vector2

        if point_index == 0:
            direction = (points[1] - points[0]).normalized()
        elif point_index == points.size() - 1:
            direction = (points[point_index] - points[point_index - 1]).normalized()
        else:
            direction = (points[point_index + 1] - points[point_index - 1]).normalized()

        var normal = Vector2(-direction.y, direction.x) * half

        left.append(points[point_index] + normal)
        right.append(points[point_index] - normal)

    for segment_index in range(points.size() - 1):
        var a = left[segment_index]
        var b = left[segment_index + 1]
        var c = right[segment_index]
        var d = right[segment_index + 1]

        _triangle(tool, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y))
        _triangle(tool, Vector3(b.x, y, b.y), Vector3(d.x, y, d.y), Vector3(c.x, y, c.y))

func _add_zebra(tool: SurfaceTool, raw_points: Array):
    var points = _to_points(raw_points)

    if points.size() < 2:
        return

        for loop_index_3 in range(points.size() - 1):
            var a = points[loop_index_3]
            var b = points[loop_index_3 + 1]
            var direction = b - a
            var length = direction.length()

            if length < 1.0:
                continue

                direction = direction.normalized()
                var across = Vector2(-direction.y, direction.x) * 1.35

                var count = clampi(int(length / 0.8), 2, 30)

                for stripe in range(count):
                    var t0 = (float(stripe) + 0.15) / float(count)
                    var t1 = minf(t0 + 0.35 / length, 1.0)

                    var center_a = a.lerp(b, t0)
                    var center_b = a.lerp(b, t1)

                    var p1 = center_a + across
                    var p2 = center_b + across
                    var p3 = center_a - across
                    var p4 = center_b - across

                    _triangle(
                    tool,
                    Vector3(p1.x, CROSSING_Y, p1.y),
                    Vector3(p2.x, CROSSING_Y, p2.y),
                    Vector3(p3.x, CROSSING_Y, p3.y)
                    )

                    _triangle(
                    tool,
                    Vector3(p2.x, CROSSING_Y, p2.y),
                    Vector3(p4.x, CROSSING_Y, p4.y),
                    Vector3(p3.x, CROSSING_Y, p3.y)
                    )


func _finish_tools(collection: Dictionary, prefix: String):
    for key in collection:
        _add_mesh(
        prefix + key,
        collection[key],
        materials.get(key, materials["concrete"])
        )


func _build_islands(islands: Array):
    var tool = _new_tool()

    for green_polygon in islands:
        var points = _to_points(green_polygon)

        if points.size() < 3:
            continue

            var triangles = Geometry2D.triangulate_polygon(points)

            for loop_index_4 in range(0, triangles.size(), 3):
                var a = points[triangles[loop_index_4]]
                var b = points[triangles[loop_index_4 + 1]]
                var c = points[triangles[loop_index_4 + 2]]

                _triangle(
                tool,
                Vector3(a.x, 0.09, a.y),
                Vector3(b.x, 0.09, b.y),
                Vector3(c.x, 0.09, c.y)
                )

                _add_mesh("PedestrianIslands", tool, materials["grass"])


func _build_signals(signal_points: Array):
    var pole_mesh = CylinderMesh.new()
    pole_mesh.top_radius = 0.045
    pole_mesh.bottom_radius = 0.06
    pole_mesh.height = 3.0

    var pole_material = _material(Color(0.12, 0.13, 0.14))
    var housing_material = _material(Color(0.08, 0.08, 0.08))
    var red_material = _material(Color(0.9, 0.04, 0.025))
    var yellow_material = _material(Color(1.0, 0.65, 0.02))
    var green_light_material = _material(Color(0.04, 0.75, 0.12))

    for point in signal_points:
        if point.size() < 2:
            continue

            var x = float(point[0])
            var z = float(point[1])

            var pole = MeshInstance3D.new()
            pole.mesh = pole_mesh
            pole.material_override = pole_material
            pole.position = Vector3(x, 1.5, z)
            city_root.add_child(pole)

            var housing = MeshInstance3D.new()
            var box = BoxMesh.new()
            box.size = Vector3(0.28, 0.75, 0.24)

            housing.mesh = box
            housing.material_override = housing_material
            housing.position = Vector3(x, 2.65, z)
            city_root.add_child(housing)

            _add_signal_lamp(x, 2.9, z, red_material)
            _add_signal_lamp(x, 2.65, z, yellow_material)
            _add_signal_lamp(x, 2.4, z, green_light_material)

            print("Sygnalizatory 3D: ", signal_points.size())


func _add_signal_lamp(x: float, y: float, z: float, mat: Material):
    var lamp = MeshInstance3D.new()
    var sphere = SphereMesh.new()

    sphere.radius = 0.075
    sphere.height = 0.15

    lamp.mesh = sphere
    lamp.material_override = mat
    lamp.position = Vector3(x, y, z + 0.13)

    city_root.add_child(lamp)


func _add_mesh(node_name: String, tool: SurfaceTool, material: Material):
    if tool.get_vertex_count() < 3:
        return

        tool.generate_normals()
        var mesh = tool.commit()

        if mesh == null:
            return

            var instance = MeshInstance3D.new()
            instance.name = node_name
            instance.mesh = mesh
            instance.material_override = material

            city_root.add_child(instance)

            print("Utworzono: ", node_name)
