class_name PartyPreview
extends CafePreview
## The café on a big night, for the window of [PrepareScreen]: every pick is there as soon as it
## is chosen. The viewer looks at the stage from between the tables, as the guests will.

const STAGE_HEIGHT := 1.25
const FROM_STAGE := Vector3(0, 1.5, -6.4)

var _stage_of_party: PartyStage


func _init() -> void:
	_floor = CafeFloor.new(TABLES, true)
	_middle = CafeRoom.at(CafeFloor.STAGE_MIDDLE, STAGE_HEIGHT)
	_step_back = FROM_STAGE
	_next_middle = _middle
	_next_step_back = _step_back
	CafeRoom.look_in(_camera, true)


func show_party(plan: PartyPlan) -> void:
	show_stage(Progress.upgrades.get(Progress.CAFE, 0), Content.place_picture(MapScreen.newest_open_place(), "night"))
	if _stage_of_party:
		_stage_of_party.queue_free()
	_stage_of_party = PartyStage.new(plan, Content.all)
	_view.add_child(_stage_of_party)
	_stage_of_party.dance()


func _process(delta: float) -> void:
	super(delta)
	if _stage_of_party and is_visible_in_tree():
		_stage_of_party.step(delta)
