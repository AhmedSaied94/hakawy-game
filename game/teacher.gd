class_name Teacher
extends Control
## Shows a new player what to touch, each thing once, on a real night.
##
## The night stands still until they did it. What they learned is kept in [Progress].

const HAND := preload("res://art/ui/hand.webp")
const HAND_SIZE := Vector2(96, 128)
## Where the finger tip is in the picture, as a part of its size.
const TIP := Vector2(0.36, 0.04)
const SWAY := 9.0
const PACE := 6.0
const MARGIN := 14.0
const WORDS: Dictionary[String, String] = {
	"order": "زبون مستنيك! دوس عليه، وزيكا ياخد طلبه ويجيبهوله",
	"pay": "شرب وانبسط، وعايز يحاسب. دوس عليه",
	"change": "الحساب %d ودفع %d، يبقى ليه %d. دوس على الورق لحد ما يكمل",
	"power": "كسبت قوة! دوس على واحدة منهم وقت الزحمة",
}

var _lesson := ""
var _time := 0.0
var _spot := Vector2.ZERO

@onready var _card: PanelContainer = %Card
@onready var _words: Label = %Words


## Points at [param spot] and says what to do there, if the player does not know it yet.
## Returns true while the lesson goes on.
func teach(lesson: String, spot: Vector2, numbers: Array = []) -> bool:
	if Progress.knows(lesson):
		return false
	_lesson = lesson
	_spot = spot
	_words.text = WORDS[lesson] % numbers
	visible = true
	_place_card()
	queue_redraw()
	return true


## The player did it.
func learned(lesson: String) -> void:
	Progress.learn(lesson)
	if lesson == _lesson:
		rest()


func rest() -> void:
	_lesson = ""
	visible = false


func lesson() -> String:
	return _lesson


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var sway := Vector2(0.3, 1.0) * (sin(_time * PACE) * 0.5 + 0.5) * SWAY
	draw_texture_rect(HAND, Rect2(_spot + sway - HAND_SIZE * TIP, HAND_SIZE), false)


## Under the hand, or over the spot when there is no room left below.
func _place_card() -> void:
	_card.size = Vector2.ZERO
	var place := Vector2(_spot.x - _card.size.x / 2.0, _spot.y + HAND_SIZE.y + MARGIN)
	if place.y + _card.size.y > size.y - MARGIN:
		place.y = _spot.y - _card.size.y - MARGIN * 3.0
	_card.position = place.clamp(Vector2.ONE * MARGIN, (size - _card.size - Vector2.ONE * MARGIN).max(Vector2.ONE * MARGIN))
