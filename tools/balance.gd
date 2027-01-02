extends SceneTree
## Plays every night many times by itself and prints how hard it is:
##   godot --headless --path . --script tools/balance.gd -- <pack folder> [rounds]
##
## Or holds every big night, with everything the deposit can buy, with one thing, and with nothing:
##   ... -- parties <number of nights won before> [rounds]
##
## Or plays the whole game from the first night, buying things on the way, and prints how
## often each night had to be played and what was owned:
##   ... -- campaign <folder with packs> <good|middle|new> [rounds] [last place]

## Nobody plays a night more often than this.
const MOST_TRIES := 15

## How every week of the first round went.
var _weeks: PackedStringArray = []


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] == "campaign":
		_play_campaign(args[1], args[2], int(args[3]) if args.size() > 3 else 3, int(args[4]) if args.size() > 4 else 1000)
	elif args[0] == "parties":
		_hold_parties(int(args[1]), int(args[2]) if args.size() > 2 else 30)
	else:
		_play_pack(args[0], int(args[1]) if args.size() > 1 else 30)
	quit()


func _play_pack(folder: String, rounds: int) -> void:
	var content := PackContent.new()
	content.add(PackFiles.open(PackStore.BUILT_IN.path_join("cairo")))
	if not folder.ends_with("cairo"):
		content.nights.clear()
		content.add(PackFiles.open(folder))
	for id in content.nights:
		var row := "%-14s %-8s" % [id, content.nights[id].goal.kind]
		for kind: String in AutoPlayer.KINDS:
			row += "  %s %s" % [kind, _summary(AutoPlayer.new(kind), content, id, rounds)]
		print(row)


func _summary(player: AutoPlayer, content: PackContent, id: String, rounds: int) -> String:
	var wins := 0
	var stars := 0
	var reached := 0.0
	for i in rounds:
		var result := player.play(ShiftSetup.from_night(content.nights[id], i % 2, content), i)
		wins += int(result.is_won)
		stars += result.stars()
		reached += float(player.shift.goal()[0]) / player.shift.goal()[1]
	return "win %3d%% stars %.1f goal %3d%%" % [100 * wins / rounds, float(stars) / rounds, 100 * reached / rounds]


func _hold_parties(nights_won: int, rounds: int) -> void:
	var content := PackContent.new()
	content.add(PackFiles.open(PackStore.BUILT_IN.path_join("cairo")))
	var ids := content.nights_of("cairo")
	var night := content.nights[ids[mini(nights_won, ids.size()) - 1]]
	for id in content.parties:
		for way: String in ["all", "one", "nothing"]:
			var plan := PartyPlan.new()
			plan.id = id
			plan.price = Street.price_of(content.parties[id], nights_won)
			if way != "nothing":
				AutoPlayer.prepare(plan, content, way == "one")
			var row := "%-11s %-8s %4d kept %4d" % [id, way, plan.price, plan.left(content.acts)]
			for kind: String in AutoPlayer.KINDS:
				var joy := 0.0
				var stars := 0.0
				for i in rounds:
					var result := AutoPlayer.new(kind).play(ShiftSetup.from_party(plan, night, content), i)
					joy += float(result.joy) / rounds
					stars += float(result.stars()) / rounds
				row += "  %s %3d joy %.1f stars" % [kind, joy, stars]
			print(row, "  ", " ".join(plan.picks))


func _play_campaign(folder: String, kind: String, rounds: int, last: int) -> void:
	var content := PackContent.new()
	content.add(PackFiles.open(PackStore.BUILT_IN.path_join("cairo")))
	for pack in DirAccess.get_directories_at(folder):
		content.add(PackFiles.open(folder.path_join(pack)))
	var ids: PackedStringArray = []
	for place in content.places_in_order():
		if content.places[place].order <= last:
			ids.append_array(content.nights_of(place))
	var diaries: Array = []
	diaries.resize(rounds)
	var task := WorkerThreadPool.add_group_task(func(round: int) -> void: diaries[round] = _play_game(content, ids, kind, round), rounds)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i in ids.size():
		var tries := 0.0
		var money := 0
		for diary: Array in diaries:
			tries += float(diary[i][0]) / rounds
			money += diary[i][1] / rounds
		print("%-16s %-8s tries %4.1f  money %6d  %s" % [ids[i], content.nights[ids[i]].goal.kind, tries, money, diaries[0][i][2]])
	print("\n".join(_weeks))


## Returns [tries, money before it, things owned] for every night. The first thing is the rival,
## with his part of the guests.
func _play_game(content: PackContent, ids: PackedStringArray, kind: String, round: int) -> Array:
	var diary := []
	var progress: Node = load("res://engine/progress.gd").new()
	progress._file = "user://balance_%s_%d.json" % [kind, round]
	for id in ids:
		var money: int = progress.money
		var tries := _play_until_won(progress, content, id, kind, round)
		var owned := "rival%d " % progress.street.share
		owned += "late[%s] " % " ".join(progress.accounts.late.keys())
		owned += " ".join(progress.upgrades.keys().map(func(key: String) -> String: return "%s%d" % [key, progress.upgrades[key]]))
		diary.append([tries, money, owned])
	progress.free()
	return diary


## Returns how often it took.
func _play_until_won(progress: Node, content: PackContent, id: String, kind: String, round: int) -> int:
	var night := content.nights[id]
	for tries in range(1, MOST_TRIES + 1):
		var setup := ShiftSetup.from_night(night, (round + tries) % 2, content, progress.losses.get(id, 0), progress.upgrades)
		StockRoom.send_zika(progress, setup)
		setup.use_accounts(progress.accounts, progress.fame)
		var result := AutoPlayer.new(kind).play(setup, hash(id) % 10000 + round * 100 + tries)
		progress.settle(night, setup, result)
		AutoPlayer.look_at_street(progress, content, round)
		AutoPlayer.hold_party(progress, content, kind, round)
		var statement := BookKeeper.keep_books(progress, content, round)
		# The rounds are played at the same time. One of them is enough to read.
		if statement and round == 0:
			_weeks.append("week %d %s before %s: %s" % [statement.week, statement.verdict, id, statement.book.sums])
		AutoPlayer.go_shopping(progress, content, 0 if kind == "new" else BookKeeper.kept_for_payday(progress, content))
		if result.is_won:
			return tries
	return MOST_TRIES
