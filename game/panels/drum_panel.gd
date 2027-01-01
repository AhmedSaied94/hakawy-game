class_name DrumPanel
extends PanelContainer
## The wedding drum: hit it whenever the ring touches it.

signal played(hits: int)

const BEATS := 20
const BEAT := 0.76
## Seconds before the first beat.
const LEAD := 1.2
## How far from the beat a hit still counts.
const TOLERANCE := 0.15
const LAST_LOOK := 0.9
## How much softer a hit off the beat sounds, in decibels.
const OFF_BEAT := -12.0

var _time := -LEAD
var _hits := 0
var _last_beat_hit := -1
var _is_done := false


func _ready() -> void:
	%Drum.button_down.connect(_hit)
	_show_hits()


func _process(delta: float) -> void:
	if _is_done:
		return
	_time += delta
	# The ring closes on the drum at every beat.
	%Ring.closeness = fposmod(_time / BEAT, 1.0)
	if _time > (BEATS - 1) * BEAT + TOLERANCE:
		_finish()


func _hit() -> void:
	var beat := roundi(_time / BEAT)
	if beat < 0 or beat >= BEATS or beat == _last_beat_hit or absf(_time - beat * BEAT) > TOLERANCE:
		Sounds.play("tak", OFF_BEAT)
		return
	Sounds.play("tak" if beat % 2 else "doum")
	Settings.buzz(Feel.BEAT)
	_last_beat_hit = beat
	_hits += 1
	_show_hits()


func _finish() -> void:
	_is_done = true
	%Hint.text = "ألف مبروك!"
	await get_tree().create_timer(LAST_LOOK).timeout
	played.emit(_hits)


func _show_hits() -> void:
	%Hits.text = "%d ضربة مظبوطة" % _hits
