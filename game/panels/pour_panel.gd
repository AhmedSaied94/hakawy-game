class_name PourPanel
extends PanelContainer
## A drink poured by hand: hold the button and let go at the golden line.

signal poured(is_perfect: bool)

## Part of the glass filled in one second.
const SPEED := 0.55
const TOLERANCE := 0.055
const LAST_LOOK := 0.85

var drink := "tea"

var _level := 0.0
var _target := randf_range(0.5, 0.82)
var _is_pouring := false
var _is_done := false


func _ready() -> void:
	%Title.text = "%s مخصوص" % Content.drink_name(drink)
	%Glass.target = _target
	%Pour.button_down.connect(_start)
	%Pour.button_up.connect(_stop)


func _exit_tree() -> void:
	Sounds.let_go()


## The game was paused while the finger was down. The player goes on from the same level.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED and _is_pouring:
		_is_pouring = false
		Sounds.let_go()


func _start() -> void:
	if not _is_done:
		_is_pouring = true
		Sounds.hold("pour")


func _process(delta: float) -> void:
	if not _is_pouring:
		return
	_level = minf(1.0, _level + SPEED * delta)
	%Glass.level = _level
	if _level >= 1.0:
		_stop()


func _stop() -> void:
	if not _is_pouring:
		return
	_is_pouring = false
	_is_done = true
	Sounds.let_go()
	var is_perfect := absf(_level - _target) <= TOLERANCE
	if is_perfect:
		Sounds.play("glass")
		Settings.buzz(Feel.POURED)
		%Pour.text = "الله ينوّر! مظبوطة"
	else:
		%Pour.text = "فاضت شوية" if _level > _target else "ناقصة شوية"
	await get_tree().create_timer(LAST_LOOK).timeout
	poured.emit(is_perfect)
