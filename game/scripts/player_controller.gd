extends CharacterBody3D

const SPEED = 7.0
const GRAVITY = 22.0
const JOYSTICK_RADIUS = 125.0
const LOOK_SENSITIVITY = 0.005

var camera_yaw = 0.0
var camera_pitch = -0.18

var joystick_id = -1
var camera_id = -1
var joystick_vector = Vector2.ZERO
var mouse_looking = false

@onready var camera_rig = $"../CameraRig"
@onready var camera = $"../CameraRig/Camera3D"


func _ready():
    position = Vector3(0, 1.2, 0)
    camera_rig.global_position = global_position + Vector3(0, 1.5, 0)
    camera_rig.rotation.y = camera_yaw
    camera.rotation.x = camera_pitch
    print("LODZ LIFE: sterowanie uruchomione")


func _joystick_center() -> Vector2:
    var s = get_viewport().get_visible_rect().size
    return Vector2(155.0, s.y - 165.0)


func _is_joystick_area(pos: Vector2) -> bool:
    var center = _joystick_center()
    var area = Rect2(center - Vector2(150, 150), Vector2(300, 300))
    return area.has_point(pos)


func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed:
            # Palec rozpoczęty w lewym dolnym obszarze jest ZAWSZE joystickiem.
            if joystick_id == -1 and _is_joystick_area(event.position):
                joystick_id = event.index
                _update_joystick(event.position)

            # Kamera dostaje wyłącznie dotyk rozpoczęty poza joystickiem.
            elif camera_id == -1:
                camera_id = event.index
        else:
            if event.index == joystick_id:
                joystick_id = -1
                joystick_vector = Vector2.ZERO

            if event.index == camera_id:
                camera_id = -1

    elif event is InputEventScreenDrag:
        if event.index == joystick_id:
            _update_joystick(event.position)
        elif event.index == camera_id:
            _rotate_camera(event.relative)

    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            mouse_looking = event.pressed
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mouse_looking else Input.MOUSE_MODE_VISIBLE

    elif event is InputEventMouseMotion and mouse_looking:
        _rotate_camera(event.relative)

    elif event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
        mouse_looking = false
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _update_joystick(pos: Vector2):
    var delta = pos - _joystick_center()
    joystick_vector = delta.limit_length(JOYSTICK_RADIUS) / JOYSTICK_RADIUS


func _rotate_camera(delta: Vector2):
    camera_yaw -= delta.x * LOOK_SENSITIVITY
    camera_pitch -= delta.y * LOOK_SENSITIVITY
    camera_pitch = clampf(camera_pitch, -0.85, 0.15)
    camera_rig.rotation.y = camera_yaw
    camera.rotation.x = camera_pitch


func _physics_process(delta):
    var input_vector = Vector2.ZERO

    if Input.is_key_pressed(KEY_A):
        input_vector.x -= 1.0
    if Input.is_key_pressed(KEY_D):
        input_vector.x += 1.0
    if Input.is_key_pressed(KEY_W):
        input_vector.y -= 1.0
    if Input.is_key_pressed(KEY_S):
        input_vector.y += 1.0

    if joystick_id != -1:
        input_vector = joystick_vector

    input_vector = input_vector.limit_length(1.0)

    var forward = -camera_rig.global_transform.basis.z
    var right = camera_rig.global_transform.basis.x
    forward.y = 0
    right.y = 0
    forward = forward.normalized()
    right = right.normalized()

    var direction = (right * input_vector.x - forward * input_vector.y).normalized()

    if direction.length_squared() > 0.001:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
        look_at(global_position + direction, Vector3.UP)
    else:
        velocity.x = move_toward(velocity.x, 0.0, SPEED * 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, SPEED * 5.0 * delta)

    if not is_on_floor():
        velocity.y -= GRAVITY * delta
    else:
        velocity.y = 0.0

    move_and_slide()
    camera_rig.global_position = global_position + Vector3(0, 1.5, 0)
