class_name TapRing
extends Control
## A ring that keeps closing in on something moving, to say: touch this.

const COLOR := Color("ffd34d")
const EDGE := Color(0.18, 0.1, 0.06, 0.75)
const PERIOD := 0.9
const WIDTH := 3.0

var _time := 0.0


func _process(delta: float) -> void:
	_time = fmod(_time + delta, PERIOD)
	queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	var largest := minf(size.x, size.y) / 2.0
	var progress := _time / PERIOD
	_ring(middle, largest * 0.72, 1.0)
	_ring(middle, lerpf(largest * 1.15, largest * 0.72, progress), progress)


func _ring(middle: Vector2, radius: float, strength: float) -> void:
	draw_arc(middle, radius, 0.0, TAU, 48, Color(EDGE, EDGE.a * strength), WIDTH + 2.0, true)
	draw_arc(middle, radius, 0.0, TAU, 48, Color(COLOR, strength), WIDTH, true)
