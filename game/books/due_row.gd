class_name DueRow
extends Button
## Somebody who wants money today. A tap stamps it as paid, or puts it off.

var id := ""


func show_due(due: Payday.Due, is_paid: bool) -> void:
	id = due.id
	set_pressed_no_signal(is_paid)
	# Everything is in the envelope already. There is nothing to put off.
	disabled = due.amount == 0
	%Mark.is_paid = is_paid
	%Name.text = due.name
	%Note.text = due.note
	%Sum.text = "%d ج" % due.amount
	accessibility_name = "%s، %d جنيه، %s" % [due.name, due.amount, StampMark.PAID if is_paid else StampMark.LATER]
