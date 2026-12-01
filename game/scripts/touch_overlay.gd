extends Control

@onready var player = get_node("../../Player")


func _ready():
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta):
    queue_redraw()


func _draw():
    var center = player._joystick_center()

    # Duża podstawa joysticka
    draw_circle(center, 105, Color(0.08, 0.10, 0.13, 0.48))
    draw_arc(center, 105, 0, TAU, 64, Color(1, 1, 1, 0.75), 4)

    # Uchwyt
    var knob = center + player.joystick_vector * 85.0
    draw_circle(knob, 38, Color(0.82, 0.89, 1.0, 0.82))
    draw_arc(knob, 38, 0, TAU, 48, Color(1, 1, 1, 0.85), 2)
