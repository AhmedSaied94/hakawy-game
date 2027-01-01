class_name Mood
extends Control
## Weather and light over a picture: rain, a dark street, or paper confetti at a wedding.

const CONFETTI: Array[Color] = [Color("f2c445"), Color("b84a58"), Color("38a39a"), Color("f6e7c6")]
const DROPS := 90
const SCRAPS := 46

## "", "rain", "party", "dark" or "sand".
var kind := "":
	set(value):
		kind = value
		set_process(kind in ["rain", "party", "sand"])
		queue_redraw()

var _time := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	match kind:
		"dark":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.08, 0.62))
		"rain":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.16, 0.24, 0.28))
			for i in DROPS:
				var at := _fall(i, 900.0)
				draw_line(at, at + Vector2(-5, 22), Color(0.8, 0.88, 0.95, 0.4), 1.5)
		"sand":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.78, 0.5, 0.2, 0.34))
			for i in DROPS:
				var at := _fall(i, 60.0)
				at.x = fposmod(at.x + _time * (380.0 + 40.0 * (i % 7)), size.x + 80.0) - 40.0
				draw_line(at, at + Vector2(46, 5), Color(0.96, 0.8, 0.5, 0.32), 1.5)
		"party":
			for i in SCRAPS:
				var at := _fall(i, 70.0)
				draw_set_transform(at + Vector2(sin(_time * 1.6 + i) * 14.0, 0), _time * 2.0 + i)
				draw_rect(Rect2(-4, -2.5, 8, 5), CONFETTI[i % CONFETTI.size()])


## Scattered without a random generator, so the pieces keep their places between frames.
func _fall(number: int, speed: float) -> Vector2:
	var pace := speed * (0.8 + 0.4 * fposmod(number * 0.37, 1.0))
	return Vector2(fposmod(number * 0.618, 1.0) * size.x, fposmod(number * 0.271 * size.y + _time * pace, size.y + 40.0) - 20.0)
