class_name CafeArt
## Names and icons of the menu drinks and the café objects.

const DRINKS: Dictionary[String, String] = {
	"tea": "شاي",
	"mint": "شاي بالنعناع",
	"greent": "شاي أخضر",
	"coffee": "قهوة",
	"mahwg": "قهوة محوّجة",
	"yansoon": "ينسون",
	"helba": "حلبة",
	"cinn": "قرفة بالحليب",
	"sahlab": "سحلب",
	"karkade": "كركديه",
	"nescafe": "نسكافيه",
	"hotch": "هوت شوكليت",
	"capp": "كابتشينو",
	"lemon": "ليمون",
	"asab": "عصير قصب",
	"mango": "عصير مانجا",
	"portoqan": "عصير برتقال",
	"farawla": "فراولة",
	"batikh": "عصير بطيخ",
	"roman": "عصير رمان",
	"gawafa": "جوافة بلبن",
	"moz": "موز بلبن",
	"cocktail": "كوكتيل",
	"icecof": "آيس كوفي",
	"sobia": "سوبيا",
	"tamr": "تمر هندي",
	"kharoub": "خروب",
	"erksous": "عرقسوس",
	"zabado": "زبادي خلاط",
}

const OBJECTS: Dictionary[String, String] = {
	"stove": "وابور الجاز",
	"tray": "صينية نحاس",
	"table": "ترابيزة وكرسي",
	"screen": "شاشة الماتش",
	"till": "ماكينة حساب",
}


## Pictures of drinks that came in packs.
static var added_drinks: Dictionary[String, Texture2D] = {}


static func has_drink(key: String) -> bool:
	return DRINKS.has(key) or added_drinks.has(key)


static func drink_icon(key: String) -> Texture2D:
	return added_drinks[key] if added_drinks.has(key) else load("res://art/drinks/%s.svg" % key)


static func object_icon(key: String) -> Texture2D:
	return load("res://art/cafe/%s.svg" % key)
