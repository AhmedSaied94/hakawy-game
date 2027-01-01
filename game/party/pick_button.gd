class_name PickButton
extends Button
## Something for a big night that the player can hire or leave. See "acts" in [PackContent].

var id := ""


func _init() -> void:
	theme_type_variation = &"PickCard"
	toggle_mode = true


func show_act(act_id: String, act: Dictionary, price: int) -> void:
	id = act_id
	%Title.text = act.name
	%Note.text = act.note
	%Price.text = "%d ج" % price


## [param can_be_had] is false when the money or the evening is not enough for it.
func show_state(is_picked: bool, can_be_had: bool) -> void:
	set_pressed_no_signal(is_picked)
	disabled = not is_picked and not can_be_had
	%Words.modulate.a = 0.5 if disabled else 1.0
