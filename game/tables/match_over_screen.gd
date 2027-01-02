class_name MatchOverScreen
extends MarginContainer
## A match is over: who won, the score, and what it brought. It was settled at the table already.

signal left
signal again

const WON_INK := Color("ffe08a")
const LOST_INK := Color("e9b9a6")
const COINS_AFTER := 0.9

var game := TableRecords.DOMINO
var kind := 0
var seats := 2
var is_won := false
var score: PackedInt32Array = [0, 0]
var prize := TableRecords.Prize.new()

@onready var _view: WaitView = %View


func _ready() -> void:
	_connect_keys()
	var is_for_fun := game == TableRecords.CARDS and kind == TableScreen.SHAYEB
	_show_view()
	%Heading.text = _heading(is_for_fun)
	%Heading.add_theme_color_override(&"font_color", WON_INK if is_won else LOST_INK)
	%Board.visible = not is_for_fun
	%Mine.text = "إنتوا" if seats == 4 else "إنت"
	%MySum.text = str(score[0])
	%Theirs.text = "هم" if seats == 4 else Content.person_name(WaitView.WHO[game])
	%TheirSum.text = str(score[1])
	%Prize.text = _about(is_for_fun)
	_speak()
	_celebrate()


func _connect_keys() -> void:
	%Leave.pressed.connect(left.emit)
	%Again.pressed.connect(again.emit)


func _show_view() -> void:
	# The newest cup still stands on the table.
	_view.show_cups(Progress.games.cups.size() - (1 if prize.cup else 0))
	_view.show_game(game)
	_view.show_end(is_won, not prize.cup.is_empty())


func _celebrate() -> void:
	Sounds.play("win" if is_won else "sulk")
	Settings.buzz(Feel.WIN if is_won else Feel.TAP)
	if prize.cup:
		Sounds.play("cheer")
	if prize.money:
		# After the fanfare, or nobody hears them.
		create_tween().tween_callback(Sounds.play.bind("coins")).set_delay(COINS_AFTER)


func _heading(is_for_fun: bool) -> String:
	if is_for_fun:
		return "نجيت!" if is_won else "الشايب معاك!"
	return "كسبت العشرة!" if is_won else "راحت عليك"


func _about(is_for_fun: bool) -> String:
	if is_for_fun:
		return "الشايب للضحك، مفيهوش فلوس."
	if not is_won:
		return "ولا يهمك، اللعب هنا ببلاش. جرّب تاني."
	var places := Content.all.places
	if prize.cup:
		return "كاس %s بقى على رفّك! خدت %d ج، وشهرة %d." % [places[prize.cup].name, prize.money, prize.fame]
	var told: PackedStringArray = []
	if prize.money:
		told.append("أول مكسب بعد الشغل: %d ج." % prize.money)
	if prize.is_stamped:
		told.append("وخدت ختم ال%s على كاس %s." % [GamesScreen.NAMES[game], places[Progress.games.next_cup(Journey.places_so_far())].name])
	return "\n".join(told) if told else "الفلوس على أول مكسب بعد كل ليلة شغل."


## Who says something about it, and what.
func _last_words() -> Array:
	var who := WaitView.WHO[game]
	return [who, TableTalk.line(who, TableTalk.LOSE if is_won else TableTalk.WIN)]


func _speak() -> void:
	var said := _last_words()
	var who: String = said[0]
	var words: String = said[1]
	%Talk.visible = not words.is_empty()
	%TalkText.text = "«%s»" % words
	var recording := Content.line(who, words) if words else null
	Sounds.speech.say(recording, who, Speech.Urgency.ALERT)
	if recording:
		_view.say(recording.get_length())
