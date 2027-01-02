class_name NewsTag
extends Label
## Hangs on a button that has something new behind it.

enum About { SHOP, STREET, BOOKS, GAMES }

@export var about := About.SHOP


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	theme_type_variation = &"NewsTag"
	Progress.changed.connect(refresh)
	refresh()


func refresh() -> void:
	match about:
		About.SHOP:
			var news := Progress.news(Content.all).size()
			visible = news > 0
			text = "%d جديد" % news
		About.STREET:
			text = "%d%% ليك" % (100 - Progress.street.share)
		About.BOOKS:
			var late: int = Progress.accounts.late.values().reduce(func(sum: int, amount: int) -> int: return sum + amount, 0)
			text = "عليك %d ج" % late if late else "القبض بعد %d" % Progress.accounts.nights_to_payday()
		About.GAMES:
			visible = not Progress.games.news(Progress.stars.size()).is_empty()
			text = "جديد"
