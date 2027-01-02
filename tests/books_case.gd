class_name BooksCase
extends TestCase
## Base of the tests about the books of the café.

const FILE := "user://test_books.json"
const PROGRESS := preload("res://engine/progress.gd")

var progress: Node = PROGRESS.new()
var content := PackContent.new()
var accounts: Accounts:
	get:
		return progress.accounts


func _init() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	progress._file = FILE
	content.add(PackFiles.open("res://packs/cairo"))
	# No rival who takes his part, and round numbers, whatever the pack says.
	content.street = {}
	for thing: Dictionary in [content.accounts.workers.waiter, content.accounts.workers.coal, content.accounts.rent, content.accounts.loan]:
		thing.each_night = 0.0
	content.accounts.workers.waiter.price = 40.0
	content.accounts.workers.coal.price = 25.0
	content.accounts.rent.price = 600.0
	content.accounts.loan.price = 500.0


func _exit_tree() -> void:
	progress.free()


## So many nights were won, and these chapters were read.
func open_books(chapters: PackedStringArray, nights_won := 40) -> void:
	for id in content.nights.keys().slice(0, mini(nights_won, content.nights.size())):
		progress.stars[id] = 1
	for i in range(progress.stars.size(), nights_won):
		progress.stars["night-%d" % i] = 1
	for id in chapters:
		read_chapter(id)


func read_chapter(id: String) -> void:
	var card := EveningCard.new()
	card.key = "chapter/" + id
	progress.close_card(card, content)


## Plays nights that were won before, so that they bring the same every time.
func play(evenings := 1, is_won := true, money := 200) -> Array:
	var night := content.nights["cairo-01"]
	var lines := []
	for i in evenings:
		var setup := ShiftSetup.from_night(night, 1, content, 0, progress.upgrades)
		setup.use_accounts(accounts, progress.fame)
		var result := ShiftResult.new()
		result.is_won = is_won
		result.money = money
		result.tips = money / 10
		result.served = 30
		lines = progress.settle(night, setup, result)
	return lines


func close(paid: PackedStringArray) -> Payday.Statement:
	return Payday.close(progress, content, paid)


func due(id: String) -> Payday.Due:
	for one in Payday.dues(accounts, content, progress.upgrades):
		if one.id == id:
			return one
	return null
