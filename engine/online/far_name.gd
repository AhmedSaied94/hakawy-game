class_name FarName
extends RefCounted
## What somebody is called at a table far away, and whose face and voice they have. Everything comes
## out of these lists: nobody can write something nasty.

## Who can be chosen. They must have a body, and lines in [FarTalk].
const FACES: PackedStringArray = ["miser", "regular", "waiter", "boss", "sultan", "n6"]
const WOMEN: PackedStringArray = ["regular", "boss"]
const MEN_TITLES: PackedStringArray = ["الكابتن", "الأسطى", "المعلم", "الباشمهندس", "الدكتور", "الأستاذ"]
const MEN_NAMES: PackedStringArray = ["ميشو", "حمادة", "سيد", "بندق", "شيكا", "رضا"]
const WOMEN_TITLES: PackedStringArray = ["الست", "الأسطى", "المعلمة", "الباشمهندسة", "الدكتورة", "الأستاذة"]
const WOMEN_NAMES: PackedStringArray = ["عزيزة", "سعاد", "بطة", "نوسة", "كريمة", "لولا"]
## There are this many of each.
const CHOICES := 6

var face := 0
var title := 0
var name := 0


static func any() -> FarName:
	var found := FarName.new()
	for what: String in ["face", "title", "name"]:
		found.set(what, randi() % CHOICES)
	return found


## Three digits, which everybody can read, whatever they are.
static func from_text(text: Variant) -> FarName:
	var found := FarName.new()
	if text is String and text.length() == 3 and text.is_valid_int():
		found.face = int(text[0]) % CHOICES
		found.title = int(text[1]) % CHOICES
		found.name = int(text[2]) % CHOICES
	return found


func to_text() -> String:
	return "%d%d%d" % [face, title, name]


func who() -> String:
	return FACES[face]


func is_woman() -> bool:
	return who() in WOMEN


func title_text() -> String:
	return (WOMEN_TITLES if is_woman() else MEN_TITLES)[title]


## Without the title, for narrow places.
func short() -> String:
	return (WOMEN_NAMES if is_woman() else MEN_NAMES)[name]


func full() -> String:
	return "%s %s" % [title_text(), short()]
