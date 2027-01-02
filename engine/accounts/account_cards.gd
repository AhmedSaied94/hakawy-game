class_name AccountCards
## What is written on the cards that come from the books: see [Accounts].


static func chapter(id: String, facts: Dictionary) -> EveningCard:
	var words: Dictionary = facts.chapters[id]
	var card := _card(Accounts.CHAPTER, id, words.title, words.talk)
	card.told = words.how
	return card


## The landlord stands at the door. [param all] is what he wants.
static func landlord(all: int, his_part: float, words: Dictionary) -> EveningCard:
	var half := ceili(all / 2.0)
	var card := _card(Accounts.LANDLORD, Accounts.RENT, words.title, words.talk)
	card.question = words.question
	card.choices = [
		{"text": "خد الـ %d ج كلهم" % all, "note": "ونبقى خالصين", "reply": words.all, "money": -all},
		{"text": "نص دلوقتي، %d ج" % half, "note": "والباقي بعد ليلتين", "reply": words.half, "money": -half},
		{"text": "مفيش يا حاج. خد من الدرج", "note": "%d%% من كل ليلة لحد ما نخلص" % roundi(his_part * 100), "reply": words.drawer, "fame": -3},
	]
	return card


## A worker needs some of their wages before the payday.
static func advance(who: String, amount: int, content: PackContent) -> EveningCard:
	var says: Dictionary = content.accounts.workers[who].says
	var half := ceili(amount / 2.0)
	var card := _card(Accounts.ADVANCE, who, "سلفة لحد القبض", says.ask)
	card.question = "%s: سلفة %d ج من الدرج دلوقتي، وتتخصم يوم القبض. نعمل إيه؟" % [content.people[who].name, amount]
	card.choices = [
		{"text": "ماشي، %d ج" % amount, "note": "المزاج يروق", "reply": says.thanks, "money": -amount, "mood": Crew.WHOLE_ADVANCE},
		{"text": "نصهم دلوقتي، %d ج" % half, "note": "أحسن من مفيش", "reply": says.thanks, "money": -half, "mood": Crew.HALF_ADVANCE},
		{"text": "مش قبل يوم القبض", "note": "المزاج يقل شوية", "reply": says.wait, "mood": Crew.NO_ADVANCE},
	]
	return card


## A worker finds that the wage is too small. [param wage] is that for one night.
static func raise(who: String, wage: int, content: PackContent) -> EveningCard:
	var says: Dictionary = content.accounts.workers[who].says
	var gift := wage * Crew.GIFT_NIGHTS
	var card := _card(Accounts.RAISE, who, "كلمة على اليومية", [says.raise])
	card.question = "يومية %s دلوقتي %d ج. نزوّدها؟" % [content.people[who].name, wage]
	card.choices = [
		{"text": "نزوّدها %d%%" % roundi(Crew.RAISE * 100), "note": "على طول، من الليلة الجاية", "reply": says.raised, "raise": true},
		{"text": "مكافأة %d ج مرة واحدة" % gift, "note": "واليومية زي ما هي", "reply": says.raised, "money": -gift, "mood": Crew.GIFT},
		{"text": "مش دلوقتي", "note": "المزاج يقل شوية", "reply": says.wait, "mood": Crew.NO_RAISE},
	]
	return card


static func repair(id: String, price: int, facts: Dictionary) -> EveningCard:
	var device: Dictionary = facts.devices[id]
	var card := _card(Accounts.REPAIR, id, device.title, device.talk)
	card.question = "%s. الصنايعي عايز %d ج. نعمل إيه؟" % [device.note, price]
	card.choices = [
		{"text": "صلّحها دلوقتي", "note": "%d ج" % price, "reply": device.mended, "money": -price, "is_mended": true},
		{"text": "نستنى شوية", "note": "تفضل أضعف لحد ما تصلّحها من دفتر القهوة", "reply": device.waits},
	]
	return card


## Somebody wants to borrow money from the café.
static func borrow(wish: Dictionary, content: PackContent) -> EveningCard:
	var says: Dictionary = content.accounts.lending.people[wish.who]
	var half := ceili(wish.amount / 2.0)
	var nights := ArabicCount.of(wish.nights, "ليلة", "ليلتين", "ليالي")
	var card := _card(Accounts.BORROW, wish.who, "طلب سلفة", says.talk)
	card.question = "%s: المطلوب سلفة %d ج، وترجع بعد %s. نعمل إيه؟" % [content.people[wish.who].name, wish.amount, nights]
	card.choices = [
		{"text": "ماشي، %d ج" % wish.amount, "note": "السمعة +%d" % DebtBook.FAME_FOR_GIVING, "reply": says.thanks, "money": -wish.amount,
			"fame": DebtBook.FAME_FOR_GIVING, "nights": wish.nights},
		{"text": "أقدر على %d بس" % half, "note": "نص سلفة، ونص جميل", "reply": content.accounts.lending.half, "money": -half,
			"nights": wish.nights},
		{"text": "مش هقدر المرة دي", "note": "السمعة %d" % DebtBook.FAME_FOR_REFUSING, "reply": content.accounts.lending.no,
			"fame": DebtBook.FAME_FOR_REFUSING},
	]
	return card


static func _card(kind: String, about: String, title: String, talk: Array) -> EveningCard:
	var card := EveningCard.new()
	card.key = Street.BETWEEN.join([kind, about])
	card.title = title
	card.talk = talk
	return card
