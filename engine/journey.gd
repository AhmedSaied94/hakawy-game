class_name Journey
## Where the player has got to on the way through Egypt.


## The last place whose first night can be played.
static func newest_place() -> String:
	var places := Content.all.places_in_order()
	var newest := places[0]
	for place in places:
		var nights := Content.all.nights_of(place)
		if nights and Progress.is_open(nights[0], Content.all):
			newest = place
	return newest


## Every place up to the newest one, in order.
static func places_so_far() -> PackedStringArray:
	var places := Content.all.places_in_order()
	return places.slice(0, places.find(newest_place()) + 1)


## The night to play next: the first one that is open and not won yet, or the last one of all.
static func next_night() -> String:
	var nights := Content.all.all_nights()
	for id in nights:
		if not Progress.stars.has(id) and Progress.is_open(id, Content.all):
			return id
	return newest_won_night()


## The first night of all if none was won yet.
static func newest_won_night() -> String:
	var nights := Array(Content.all.all_nights())
	var won := nights.filter(func(id: String) -> bool: return Progress.stars.has(id))
	return won[-1] if won else nights[0]


## The place before this one, or nothing.
static func place_before(place: String) -> String:
	var places := Content.all.places_in_order()
	var number := places.find(place)
	return places[number - 1] if number > 0 else ""
