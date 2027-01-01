class_name PrepareScreen
extends MarginContainer
## The player spends the deposit of a big night on what makes it a good one. What is left is
## theirs.

signal left
signal agreed

const PICK := preload("res://game/party/pick_button.tscn")

var plan: PartyPlan

var _acts := Content.all.acts

@onready var _preview: PartyPreview = %Preview
@onready var _picks: GridContainer = %Picks


func _ready() -> void:
	var party := Content.all.parties[plan.id]
	_read_people(party)
	%Title.text = "جهّز %s" % party.name
	%Deposit.text = "العربون %d ج" % plan.deposit()
	for id: String in party.picks:
		var pick: PickButton = PICK.instantiate()
		_picks.add_child(pick)
		pick.show_act(id, _acts[id], plan.cost_of(_acts[id]))
		pick.toggled.connect(_toggle.bind(id))
	%Leave.pressed.connect(left.emit)
	%Agree.pressed.connect(_agree)
	_refresh()


func _toggle(is_picked: bool, id: String) -> void:
	if not is_picked:
		plan.picks.erase(id)
	elif plan.can_add(id, _acts):
		plan.picks.append(id)
	_refresh()


func _refresh() -> void:
	for pick: PickButton in _picks.get_children():
		pick.show_state(plan.picks.has(pick.id), plan.can_add(pick.id, _acts))
	%Agree.text = "اتفقنا، وفاضلك %d ج" % plan.left(_acts)
	_preview.show_party(plan)


func _agree() -> void:
	plan.is_ready = true
	Sounds.play("coins")
	Progress.earn({"money": plan.left(_acts)})
	agreed.emit()


## Everyone who could be on the stage, before the player thinks of hiring them, and the guests.
func _read_people(party: Dictionary) -> void:
	var everyone := PartyPlan.new()
	everyone.id = plan.id
	everyone.picks.assign(party.picks)
	Content.prepare_people(PartyStage.who_comes(everyone, Content.all))
	var night := Content.night(Journey.newest_won_night())
	Content.prepare_people(CafeCrowd.who_may_come(ShiftSetup.from_party(plan, night, Content.all, Progress.upgrades)))
