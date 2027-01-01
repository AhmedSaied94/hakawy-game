class_name WayLand
extends Node3D
## Everything that stands still along the way through one place: the ground, the paving, the stops
## with their shops, the water, and the sights of the land. See [member PackContent.lands].

const PLAIN_CITY := {"ground": "street", "beside": ["tall_house", "lamp", "house", "white_house"], "far": "mosque"}
const GROUNDS: Dictionary[String, Array] = {"street": ["earth", "dark_cobble"], "sand": ["sand", "dark_sand"],
	"field": ["grass", "dark_grass"]}
const GROUND_SIZE := Vector3(70, 0.1, 30)
## So many stops are one mesh: few enough to leave out what is not in view, and enough to draw the
## rest in a few steps.
const IN_ONE := 3
const PATCHES := 4
## Shops stand at this distance from the middle, turned to the viewer a little.
const SHOP_AWAY := 2.55
const SHOP_BEHIND := 0.5
const SHOP_TURN := 0.5
## On the free side of each stop there is room for something slim.
const SLIM := 1.2
const NEAR := 1.75
const BACK := 4.0
const SHORE := -3.68
const BOATS_AT := -5.1
const BOAT_ZOOM := 1.25
const LAMP_AT := 2.25
## The sight at the end of the way.
const FAR_BEHIND := 6.5
const FAR_ZOOM := 1.7

var _land: Dictionary
var _has_water := false
var _slim: Array = []
var _meshes: Dictionary[String, ArrayMesh] = {}


## [param kinds] has one entry for every night, and [param stars] what was won.
func _init(land: Dictionary, shops: PackedStringArray, kinds: Array[WayStop.Kind], stars: PackedInt32Array) -> void:
	_land = land if land else PLAIN_CITY
	_has_water = _land.get("water", false)
	_slim = _land.beside.filter(func(sight: String) -> bool: return _wide(sight) <= SLIM)
	var last := WayRoad.stop(0).z - (shops.size() - 1) * WayRoad.GAP
	_add_ground(last)
	var shapes := Shapes.new()
	WayRoad.add_paving(shapes, shops.size())
	_add_mesh(shapes.build())
	for first in range(0, shops.size(), IN_ONE):
		shapes = Shapes.new()
		for i in range(first, mini(first + IN_ONE, shops.size())):
			_add_stop(shapes, i, shops[i], kinds[i], stars[i])
			_add_sights(shapes, i)
		_add_mesh(shapes.build())
	var far := _sight(_land.far)
	_add_mesh(far, Transform3D(Basis.from_scale(Vector3.ONE * FAR_ZOOM), Vector3(0, 0, last - FAR_BEHIND)))


func _add_ground(last: float) -> void:
	var paints := GROUNDS[_land.ground]
	var ground := CafePaint.named(paints[0])
	var patch := CafePaint.named(paints[1])
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var z := 10.0
	while z > last - GROUND_SIZE.z:
		var shapes := Shapes.new()
		shapes.box(ground, GROUND_SIZE, Vector3(0, -0.06, z - GROUND_SIZE.z / 2.0))
		for i in PATCHES * 5:
			var at := Vector3(dice.randf_range(-8, 8), -0.005, z - dice.randf() * GROUND_SIZE.z)
			shapes.cylinder(patch, dice.randf_range(0.5, 1.6), 1.6, 0.02, at, Vector3.ZERO, 9)
		if _has_water:
			shapes.box(CafePaint.sea, Vector3(30, 0.04, GROUND_SIZE.z), Vector3(SHORE - 15.0, 0.02, z - GROUND_SIZE.z / 2.0))
			shapes.box(CafePaint.foam, Vector3(0.16, 0.05, GROUND_SIZE.z), Vector3(SHORE, 0.02, z - GROUND_SIZE.z / 2.0))
		_add_mesh(shapes.build())
		z -= GROUND_SIZE.z


func _add_stop(shapes: Shapes, index: int, shop: String, kind: WayStop.Kind, stars: int) -> void:
	var at := WayRoad.stop(index)
	# The shop stands where the way has room for it.
	var side := -1.0 if at.x > 0.0 else 1.0
	var is_by_water := _has_water and side < 0.0
	WayStop.add(shapes, at, kind, stars)
	var place := Transform3D(Basis(Vector3.UP, -SHOP_TURN * side), Vector3(SHOP_AWAY * side, 0, at.z - SHOP_BEHIND))
	shapes.frame = place
	WayShop.add(shapes, index, kind != WayStop.Kind.SHUT, is_by_water)
	shapes.frame = Transform3D.IDENTITY
	add_child(WayStop.number(at, str(index + 1)))
	var letters := WayShop.letters(shop)
	letters.transform = place * letters.transform
	add_child(letters)


## Something slim beside the stop, and something wide behind the row of shops on both sides.
func _add_sights(shapes: Shapes, index: int) -> void:
	var at := WayRoad.stop(index)
	var z := at.z
	if _slim:
		var slim: String = _slim[index % _slim.size()]
		_add_sight(shapes, slim, Vector3((1.0 if at.x > 0.0 else -1.0) * (NEAR + _wide(slim)), 0, z - 0.3))
	for side: float in [-1.0, 1.0]:
		if side < 0.0 and _has_water:
			if index % 2 == 0:
				_add_sight(shapes, "boat", Vector3(BOATS_AT, 0, z - 1.0), BOAT_ZOOM)
			continue
		var wide: String = _land.beside[(index * 2 + int(side > 0.0)) % _land.beside.size()]
		_add_sight(shapes, wide, Vector3(side * (BACK + _wide(wide)), 0, z - 1.6))


func _add_sight(shapes: Shapes, sight: String, at: Vector3, zoom := 1.0) -> void:
	var turn := Basis(Vector3.UP, -signf(at.x) * 0.4)
	shapes.add_built(_sight(sight), Transform3D(turn.scaled(Vector3.ONE * zoom), at))


## A pack may be older or newer than the one with the sights. Then there is nothing to see.
func _sight(sight: String) -> ArrayMesh:
	if not _meshes.has(sight):
		_meshes[sight] = Recipe.mesh(Content.all.sights.get(sight, {}).get("parts", []))
	return _meshes[sight]


func _wide(sight: String) -> float:
	return Content.all.sights.get(sight, {}).get("wide", 1.0)


func _add_mesh(mesh: Mesh, place := Transform3D.IDENTITY) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = place
	add_child(node)
