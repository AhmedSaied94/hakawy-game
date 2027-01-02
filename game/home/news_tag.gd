class_name NewsTag
extends Label
## Hangs on a button that has something new behind it.

enum About { SHOP, STREET, BOOKS, GAMES }

@export var about := About.SHOP


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	theme_type_variation = &"NewsTag"
	Progress.changed.connect(refresh)
	Content.changed.connect(refresh)
	refresh()


func refresh() -> void:
	# A [Padlock] hangs there until then.
	visible = Padlock.nights_left(about) == 0
	match about:
		About.SHOP:
			var news := Progress.news(Content.all).size()
			visible = news > 0
			text = "%d جديد" % news
		About.STREET:
			text = "%d%% ليك" % (100 - Progress.street.share)
		About.BOOKS:
			var late: int = Progress.accounts.late.values().reduce(func(sum: int, amount: int) -> int: return sum + amount, 0)
			var owed := Progress.accounts.debts.overdue(Progress.street.evenings)
			text = "القبض بعد %d" % Progress.accounts.nights_to_payday()
			if late:
				text = "عليك %d ج" % late
			elif owed:
				text = "ليك %d ج" % owed
		About.GAMES:
			visible = not Progress.games.news(Progress.stars.size()).is_empty()
			text = "جديد"
