extends Node
## What the player has reached: money, fame, the stars of every night and what was bought.
## Autoloaded as Progress.

signal changed

const FILE := "user://progress.json"
## A night that was lost, or won before, brings only this part of its money.
const SHARE := 0.6
const FAME_PER_STAR := 3
## Lessons of the first night. Whoever won a night before there were lessons knows them.
const FIRST_LESSONS: PackedStringArray = ["order", "pay", "change"]
## Whoever won this many nights needs no lessons at all.
const OLD_HAND := 6
## The café of everybody who played before it could be rebuilt looked like its third stage.
const CAFE := "cafe"
const CAFE_OF_OLD_PLAYERS := 2
## The longest name that can still be read on the sign.
const LONGEST_NAME := 18

var money := 0
var fame := 0
## Night id to its best stars. A night that is not here was never won.
var stars: Dictionary[String, int] = {}
## Night id to how often it was lost since it was last won.
var losses: Dictionary[String, int] = {}
## Id of something from the shop to its level.
var upgrades: Dictionary[String, int] = {}
## Id of something in the shop to the highest level the player has seen for sale, counted from 1.
var seen: Dictionary[String, int] = {}
## What the player was shown how to do, each with a 1.
var lessons: Dictionary[String, int] = {}
## Decoration that was bought but is not shown, each with a 1.
var hidden: Dictionary[String, int] = {}
## What the player wrote on the sign, or nothing.
var cafe_name := ""
## The rival, and what is still to come of older answers.
var street := Street.new()
## Who wants the whole café for one evening.
var bookings := Bookings.new()
## The books: who must be paid, and what is on the shelves.
var accounts := Accounts.new()
## The games on the tables of the café.
var games := TableRecords.new()

var _file := FILE


func _ready() -> void:
	restore()


## A night opens when the one before it is won. The first night of a place needs the last
## one of the place before, so nothing can be skipped while a pack is still on its way.
func is_open(night_id: String, content: PackContent) -> bool:
	var place: String = content.nights[night_id].place
	var nights := content.nights_of(place)
	var number := nights.find(night_id)
	if number > 0:
		return stars.has(nights[number - 1])
	var order := int(content.places[place].order)
	if order == 1:
		return true
	for other in content.places:
		if int(content.places[other].order) == order - 1:
			var before := content.nights_of(other)
			return not before.is_empty() and stars.has(before[-1])
	return false


## Books a finished night. Returns the money lines to show: [[what, how much], ...]. Most have a
## third entry: their line in the [WeekBook].
func settle(night: Dictionary, setup: ShiftSetup, result: ShiftResult) -> Array:
	if setup.plan:
		return _settle_party(setup, result)
	var is_first_win := result.is_won and not stars.has(night.id)
	var earned := result.money if is_first_win else roundi(result.money * SHARE)
	var lines := [["مكسب الوردية", earned, WeekBook.SALES]]
	if result.is_won and setup.bonus:
		lines.append(["مكافأة قرارك", setup.bonus, WeekBook.REWARDS])
	if setup.cost:
		lines.append(["مصاريف قرارك", -setup.cost, WeekBook.CHOICES])
	if is_first_win:
		lines.append(["جايزة الليلة", int(night.reward), WeekBook.REWARDS])
	var is_rival_here := street.is_open(setup.content, stars.size())
	if is_rival_here:
		lines.append_array(_line_of_rival(lines, setup.content.street))
	_take_in(lines, setup, result, street.evenings + 1)
	street.end_evening(result.stars(), is_rival_here)
	if is_first_win:
		street.remember(Street.NIGHT, night.id, setup.choice, night.choices[setup.choice])
	if result.is_won:
		fame += FAME_PER_STAR * result.stars() + (setup.fame if is_first_win else 0)
		stars[night.id] = maxi(result.stars(), stars.get(night.id, 0))
		losses.erase(night.id)
	else:
		fame -= 1
		losses[night.id] = losses.get(night.id, 0) + 1
	fame = maxi(0, fame)
	save()
	changed.emit()
	return lines


## Books a big night. It is played once, whatever comes of it.
func _settle_party(setup: ShiftSetup, result: ShiftResult) -> Array:
	var is_rival_here := street.is_open(setup.content, stars.size())
	var lines := [["بقشيش المعازيم", result.money, WeekBook.TIPS]]
	street.end_evening(result.stars(), is_rival_here)
	lines.append(bookings.finish(result.stars(), street.evenings) + [WeekBook.PARTIES])
	_take_in(lines, setup, result, street.evenings)
	earn({"fame": Bookings.FAME[result.stars()]})
	return lines


## Adds the lines of an evening to the money, and what the books want at once to the lines.
func _take_in(lines: Array, setup: ShiftSetup, result: ShiftResult, evenings: int) -> void:
	money = maxi(0, money + WeekBook.total(lines))
	var spent := accounts.end_evening(setup, result, lines, money, evenings)
	money = maxi(0, money + WeekBook.total(spent))
	lines.append_array(spent)


## A part of everything that came in goes to the rival, or comes from him.
func _line_of_rival(lines: Array, rival: Dictionary) -> Array:
	var income: int = lines.reduce(func(sum: int, line: Array) -> int: return sum + maxi(0, line[1]), 0)
	var part := roundi(income * street.percent() / 100.0)
	return [[rival.lost if part < 0 else rival.won, part, WeekBook.RIVAL]] if part else []


## The player has read a card, and gave answer number [param choice] if it asked something.
func close_card(card: EveningCard, content: PackContent, choice := 0) -> void:
	if card.is_of_accounts():
		street.last_card = street.evenings
		# The books have written it down themselves.
		earn(accounts.close_card(card, choice, content.accounts, stars.size(), street.evenings), WeekBook.NOWHERE)
		return
	if card.is_booking():
		bookings.close_card(card, choice, street.evenings)
		# One card an evening is enough.
		street.last_card = street.evenings
		earn({})
		return
	earn(street.close_card(card, choice, street.is_open(content, stars.size())))


## Adds, or takes away, money and fame. [param what] is its line in the books.
func earn(gain: Dictionary, what := WeekBook.OTHER) -> void:
	money = maxi(0, money + int(gain.get("money", 0)))
	accounts.book.add(what, int(gain.get("money", 0)))
	fame = maxi(0, fame + int(gain.get("fame", 0)))
	save()
	changed.emit()


## Pays for something that wins guests back from the rival. Returns false if it cannot be had.
func play_trick(trick: Dictionary) -> bool:
	var price := Street.price_of(trick, stars.size())
	if price > money or not street.can_play_trick():
		return false
	money -= price
	accounts.book.add(WeekBook.STREET, -price)
	street.play_trick(trick)
	save()
	changed.emit()
	return true


func all_stars() -> int:
	return stars.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)


## What the next level of something in the shop costs, or -1 if there is none.
func price_of(id: String, content: PackContent) -> int:
	var prices: Array = content.upgrades[id].prices
	var level: int = upgrades.get(id, 0)
	return int(prices[level]) if level < prices.size() else -1


## How many more nights must be won before the shop has the next level.
func nights_until(id: String, content: PackContent) -> int:
	var nights: Array = content.upgrades[id].get("nights", [])
	var level: int = upgrades.get(id, 0)
	return maxi(0, int(nights[level]) - stars.size()) if level < nights.size() else 0


func can_buy(id: String, content: PackContent) -> bool:
	var price := price_of(id, content)
	return price > 0 and price <= money and is_for_sale(id, content)


## Could it be bought with enough money?
func is_for_sale(id: String, content: PackContent) -> bool:
	return price_of(id, content) > 0 and nights_until(id, content) == 0 and missing_for(id, content).is_empty()


## What must be bought before it, as [id, level], or an empty list.
func missing_for(id: String, content: PackContent) -> Array:
	var needs: Dictionary = content.upgrades[id].get("needs", {})
	for other: String in needs:
		if upgrades.get(other, 0) < needs[other]:
			return [other, int(needs[other])]
	return []


## Things for sale that the player has not seen in the shop yet.
func news(content: PackContent) -> PackedStringArray:
	return PackedStringArray(content.upgrades.keys().filter(func(id: String) -> bool:
		return is_for_sale(id, content) and seen.get(id, 0) <= upgrades.get(id, 0)))


## The player looked around in the shop.
func see_all(content: PackContent) -> void:
	for id in news(content):
		seen[id] = upgrades.get(id, 0) + 1
	save()


## Returns false if it is not for sale, or too expensive.
func buy(id: String, content: PackContent) -> bool:
	if not can_buy(id, content):
		return false
	accounts.book.add(WeekBook.SHOP, -price_of(id, content))
	money -= price_of(id, content)
	upgrades[id] = upgrades.get(id, 0) + 1
	hidden.erase(id)
	save()
	changed.emit()
	return true


## Does the player know how this is done?
func knows(lesson: String) -> bool:
	return lessons.has(lesson) or stars.size() >= OLD_HAND or (FIRST_LESSONS.has(lesson) and not stars.is_empty())


func learn(lesson: String) -> void:
	if not lessons.has(lesson):
		lessons[lesson] = 1
		save()


## Shows something that was bought, or puts it away.
func show_thing(id: String, is_shown: bool) -> void:
	if is_shown:
		hidden.erase(id)
	else:
		hidden[id] = 1
	save()
	changed.emit()


func name_cafe(name: String) -> void:
	cafe_name = name.strip_escapes().strip_edges().left(LONGEST_NAME)
	save()
	changed.emit()


## Written beside the old file first, so a crash in the middle cannot lose everything.
func save() -> void:
	var file := FileAccess.open(_file + ".new", FileAccess.WRITE)
	if file == null:
		push_error("Cannot save the game: " + error_string(FileAccess.get_open_error()))
		return
	var text := JSON.stringify({"money": money, "fame": fame, "stars": stars, "losses": losses, "upgrades": upgrades, "seen": seen,
		"lessons": lessons, "hidden": hidden, "cafe_name": cafe_name, "street": street.to_json(), "bookings": bookings.to_json(),
		"accounts": accounts.to_json(), "games": games.to_json()})
	file.store_string(text)
	file.close()
	# On a full phone the file ends up empty or cut short, and Godot reports no error. The old
	# file is worth more than that, so read the new one back first.
	if FileAccess.get_file_as_string(_file + ".new") != text:
		push_error("Cannot save the game: the file could not be written")
		return
	var error := DirAccess.rename_absolute(_file + ".new", _file)
	if error != OK:
		push_error("Cannot save the game: " + error_string(error))


func restore() -> void:
	if not FileAccess.file_exists(_file):
		return
	var data: Variant = PackFiles.parse(FileAccess.get_file_as_bytes(_file))
	if data is not Dictionary:
		push_error("The saved game cannot be read. Starting over.")
		return
	money = maxi(0, _number(data.get("money")))
	fame = maxi(0, _number(data.get("fame")))
	_take_numbers(data.get("stars"), stars)
	_take_numbers(data.get("losses"), losses)
	_take_numbers(data.get("upgrades"), upgrades)
	_take_numbers(data.get("seen"), seen)
	_take_numbers(data.get("lessons"), lessons)
	_take_numbers(data.get("hidden"), hidden)
	cafe_name = data.cafe_name.left(LONGEST_NAME) if data.get("cafe_name") is String else ""
	street = Street.from_json(data.get("street"))
	bookings = Bookings.from_json(data.get("bookings"))
	accounts = Accounts.from_json(data.get("accounts"))
	games = TableRecords.from_json(data.get("games"))
	if not data.has("lessons") and not stars.is_empty() and not upgrades.has(CAFE):
		upgrades[CAFE] = CAFE_OF_OLD_PLAYERS


func _take_numbers(from: Variant, to: Dictionary[String, int]) -> void:
	to.clear()
	if from is Dictionary:
		for id: String in from:
			to[id] = maxi(0, _number(from[id]))


func _number(value: Variant) -> int:
	return int(value) if value is float or value is int else 0
