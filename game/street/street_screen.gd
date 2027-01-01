class_name StreetScreen
extends MarginContainer
## The player's café and the rival's, whose guests are whose, and what can be done about it.

signal left

const ROW := preload("res://game/street/trick_row.tscn")

var _rival: Dictionary = Content.all.street

@onready var _view: StreetView = %View
@onready var _bar: ShareBar = %Bar
@onready var _meaning: Label = %Meaning


func _ready() -> void:
	%Leave.pressed.connect(left.emit)
	_view.build(_rival, Progress.street.share, Progress.upgrades.get(Progress.CAFE, 0))
	_bar.share = Progress.street.share
	_meaning.text = meaning_of(Progress.street.percent())
	for trick: Dictionary in _rival.tricks:
		var row: TrickRow = ROW.instantiate()
		%Tricks.add_child(row)
		row.show_trick(trick)
		row.played.connect(_play.bind(trick))
	Progress.changed.connect(_refresh)
	_refresh()


## What the part of the guests does to the money of a night.
static func meaning_of(percent: int) -> String:
	if percent == 0:
		return "الشارع مقسوم بالعدل الليلة دي"
	return ("بيخطف %d%% من إيراد كل ليلة" if percent < 0 else "زباينه بتزوّد إيرادك %d%% كل ليلة") % absi(percent)


func _play(trick: Dictionary) -> void:
	if not Progress.play_trick(trick):
		return
	Sounds.play("win")
	_view.show_share(Progress.street.share)
	_bar.move_to(Progress.street.share)
	_meaning.text = "%s: «%s»" % [Content.person_name(trick.reply[0]), trick.reply[1]]
	BookTalk.speak(trick.reply)


func _refresh() -> void:
	var share := Progress.street.share
	%Money.text = "%d ج" % Progress.money
	%Ours.text = "قهوتك %d%%" % (100 - share)
	%His.text = "%s %d%%" % [_rival.name, share]
	%Hint.text = _hint()
	if share == 0:
		%Leave.text = "شوف عايز إيه"


func _hint() -> String:
	if Progress.street.share == 0:
		return "%s بيشاورلك بحاجة بيضا!" % Content.person_name(_rival.who)
	return "حركة واحدة كل ليلة" if Progress.street.can_play_trick() else "عملت حركتك. العب ليلة وارجع"
