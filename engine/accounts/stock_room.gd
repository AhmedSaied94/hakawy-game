class_name StockRoom
## Buys what the drinks are made of, between two nights. What is there is in [Accounts].

## There is room for this much of each good, and for more after every time the café was rebuilt.
const ROOM := 80
const ROOM_FOR_STAGE := 25
## Nobody knows how many guests will come. A little more is better.
const SPARE := 1.2
## Whoever buys for the whole week pays less, and Zika wants something for his walks.
const WEEK_PRICE := 0.9
const ZIKA_PRICE := 1.1
## Drinks in one night, until there was one to count them.
const FIRST_ORDERS := 45.0


static func room(stage: int) -> int:
	return ROOM + ROOM_FOR_STAGE * stage


## What a night with this menu is going to use of each good.
static func need(setup: ShiftSetup, orders: float) -> Dictionary[String, int]:
	var sums: Dictionary[String, float] = {}
	var share := Shift.RECIPE_SHARE if setup.recipes else 0.0
	for part: Array in [[setup.menu, 1.0 - share], [setup.recipes, share]]:
		for drink: String in part[0]:
			var needs := Pantry.needs_of(setup.content.drinks.get(drink, {}))
			for good: String in needs:
				sums[good] = sums.get(good, 0.0) + needs[good] * part[1] / part[0].size()
	var found: Dictionary[String, int] = {}
	for good in sums:
		found[good] = ceili(sums[good] * orders * SPARE)
	return found


## How much of each good to buy so that there is enough for [param nights] nights like this one,
## as far as there is room.
static func missing(stock: Dictionary[String, int], need_of_night: Dictionary[String, int], nights: int,
		most: int) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for good in need_of_night:
		var amount: int = mini(most, need_of_night[good] * nights) - stock.get(good, 0)
		if amount > 0:
			found[good] = amount
	return found


static func price_of(amounts: Dictionary[String, int], goods: Dictionary, times := 1.0) -> int:
	var sum := 0.0
	for good in amounts:
		sum += amounts[good] * float(goods.get(good, {}).get("price", 0.0))
	return ceili(sum * times)


## Pays and fills the shelves. Returns false if there is not enough money.
static func buy(progress: Node, amounts: Dictionary[String, int], goods: Dictionary, times := 1.0) -> bool:
	var price := price_of(amounts, goods, times)
	if amounts.is_empty() or price > progress.money:
		return false
	var stock: Dictionary[String, int] = progress.accounts.stock
	for good in amounts:
		stock[good] = stock.get(good, 0) + amounts[good]
	progress.earn({"money": -price}, WeekBook.STOCK)
	return true


## What should be bought before this night. Nothing, as long as others buy it.
static func missing_for(setup: ShiftSetup, accounts: Accounts) -> Dictionary[String, int]:
	var nothing: Dictionary[String, int] = {}
	if not accounts.counts(Accounts.STOCK) or setup.plan:
		return nothing
	return missing(accounts.stock, need(setup, accounts.orders), 1, room(setup.looks.get("stage", 0)))


## Is Zika going to get what is missing? Only if he was asked to, and there is enough money for him.
static func zika_goes(progress: Node, setup: ShiftSetup) -> bool:
	var price := price_of(missing_for(setup, progress.accounts), setup.content.accounts.get("goods", {}), ZIKA_PRICE)
	return progress.accounts.buys and price <= progress.money


## He goes to the merchant by himself before a night.
static func send_zika(progress: Node, setup: ShiftSetup) -> void:
	if zika_goes(progress, setup):
		buy(progress, missing_for(setup, progress.accounts), setup.content.accounts.get("goods", {}), ZIKA_PRICE)
