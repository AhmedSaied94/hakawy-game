class_name CardSitting
extends Sitting
## What all games of cards have in common: hands that are held, and cards that fly and turn over.

const HAND_AT := Vector3(0, 0.085, 0.535)
const LEAN := 0.62
const ZOOM := 1.78
const PICKED := Vector3(0, 0.05, -0.07)
## More cards than this overlap each other.
const WIDE := 0.2
const WIDEST := 0.92
const MANY := 5
const ZOOM_OF_MANY := 1.4
const FAN := 0.05
const ACROSS_AT := Vector3(0, 0.09, -0.43)
const ACROSS_LEAN := 1.2
const ACROSS_GAP := 0.09
const ACROSS_WIDEST := 0.5
## One card lies this much higher than the last one, so that they do not shine through.
const SHEET := 0.0022
const FLIGHT := 0.32
const TOUCH := 62.0


## Below the cards, where nothing is in the way when one is lifted.
func hint_at() -> float:
	return 392.0


## Where card number [param i] of the player's own is held.
func _my_place(i: int, count: int, is_picked := false) -> Transform3D:
	var gap := minf(WIDE, WIDEST / maxi(1, count))
	var part := i - (count - 1) / 2.0
	var at := HAND_AT + Vector3(part * gap, i * SHEET, absf(part) * 0.012)
	return _leans(at + (PICKED if is_picked else Vector3.ZERO), LEAN, -part * FAN * minf(1.0, 4.0 / maxi(1, count)),
		ZOOM if count <= MANY else ZOOM_OF_MANY)


## The one across holds theirs so that the player sees the backs.
func _across_place(i: int, count: int) -> Transform3D:
	var gap := minf(ACROSS_GAP, ACROSS_WIDEST / maxi(1, count))
	var part := i - (count - 1) / 2.0
	return _leans(ACROSS_AT + Vector3(part * gap, 0, i * SHEET), ACROSS_LEAN + PI, part * FAN, 1.1)


func _new_card(number: int, from: Transform3D) -> MeshInstance3D:
	var card := view.add(view.pieces.card(number), from)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return card


func _fly(card: MeshInstance3D, to: Transform3D, delay := 0.0) -> void:
	view.move(card, to, FLIGHT * pace, delay * pace)


## Lying with the back up.
static func _face_down(at: Vector3, turn := 0.0, zoom := 1.0) -> Transform3D:
	return Transform3D((Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI)).scaled(Vector3.ONE * zoom), at)
