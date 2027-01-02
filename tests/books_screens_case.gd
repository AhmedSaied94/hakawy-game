class_name BooksScreensCase
extends TestCase
## Base of the tests about the screens of the books.

var _facts: Dictionary = Content.all.accounts


func _enter_tree() -> void:
	# The shutter is up already.
	HomeScreen._was_opened = true
	Progress._file = "user://test_books_screens.json"
	for list: Dictionary in [Progress.stars, Progress.upgrades, Progress.losses]:
		list.clear()
	Progress.street = Street.new()
	Progress.bookings = Bookings.new()
	Progress.accounts = Accounts.new()
	Progress.money = 5000
	Progress.fame = 50


func _exit_tree() -> void:
	Progress.accounts = Accounts.new()
	Progress.stars.clear()


## The books are open as if the player had read these chapters long ago.
func _open(chapters: PackedStringArray, days := 2) -> void:
	for id in chapters:
		Progress.accounts.chapters[id] = 1
	Progress.accounts.days = days


func _add(path: String, prepare := Callable()) -> Control:
	var screen: Control = load(path).instantiate()
	if prepare:
		prepare.call(screen)
	add_child(screen)
	return screen


func _ledger(page := LedgerScreen.WEEK) -> LedgerScreen:
	return _add("res://game/books/ledger_screen.tscn", func(screen: LedgerScreen) -> void: screen.page = page)


func _game() -> Game:
	return _add("res://game/game.tscn")


## Everything that is written somewhere on a screen.
func _words(node: Node) -> String:
	var found := ""
	for child in node.get_children():
		if child is Label or child is Button:
			found += child.text + "\n"
		found += _words(child)
	return found


func _button(node: Node, words: String) -> Button:
	for child in node.get_children():
		if child is Button and child.text.contains(words):
			return child
		var inside := _button(child, words)
		if inside:
			return inside
	return null


func _press(screen: TalkScreen, number := 0) -> void:
	(screen._buttons.get_child(number) as Button).pressed.emit()
