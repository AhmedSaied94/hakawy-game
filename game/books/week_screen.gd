class_name WeekScreen
extends MarginContainer
## How the week went, after everybody was paid.

signal left

var statement: Payday.Statement


func _ready() -> void:
	var words: Dictionary = Content.all.accounts.words
	%Heading.text = "كشف الأسبوع %d" % statement.week
	%Money.text = "%d ج" % Progress.money
	%View.show_evening(Progress.accounts, Content.all.accounts, Progress.money, statement.book)
	%Page.week(statement.book, "مكسب الأسبوع")
	if statement.news:
		%Page.saying(statement.news)
	%Saying.text = "%s\n%s" % [BookTalk.quote(words[statement.voice]), BookTalk.quote(words[statement.verdict])]
	%Go.pressed.connect(left.emit)
	# Whoever talked about the payday may not be done yet, and only one line can wait.
	Sounds.speech.hush()
	for line: String in [statement.voice, statement.verdict]:
		BookTalk.say(line)
