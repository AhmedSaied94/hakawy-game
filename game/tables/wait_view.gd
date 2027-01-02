class_name WaitView
extends CloseUp
## Somebody waits for the player behind a game, or has just finished one. The cups stand on the wall.

const EYE := Vector3(0, 0.92, 1.36)
const LOOK_AT := Vector3(0, 0.2, -0.45)
const SEEN_WIDTH := 52.0
const WHO: Dictionary[String, String] = {TableRecords.DOMINO: "miser", TableRecords.TAWLA: "coal", TableRecords.CARDS: "regular"}
## Tiles that lie about: their numbers, the place, the turn. Without numbers the back is up.
const TILES: Array[Array] = [[6, 6, 0.0, 0.1, 0.0], [6, 5, 0.125, 0.1, 1.57], [6, 1, -0.125, 0.1, -1.57], [5, 5, 0.245, 0.1, 0.0],
	[1, 3, -0.28, 0.1, -1.57], [-1, 0, -0.3, 0.36, 0.7], [-1, 0, -0.12, 0.4, 2.2], [4, 2, 0.1, 0.37, 1.1], [-1, 0, 0.3, 0.33, 0.2],
	[3, 0, 0.44, 0.2, -0.6], [-1, 0, -0.42, 0.2, 0.3]]
const TILE_ZOOM := 1.25
const BOARD_ZOOM := 0.84
const BOARD_AT := Vector3(0, 0, 0.05)
## The fan of cards in front, and the three behind it.
const FAN: PackedInt32Array = [32, 12, 24, 49, 13]
const BEHIND: PackedInt32Array = [35, 40, 3]
const CUP_AT := Vector3(-0.2, 0, 0.36)
const LONG := 3600.0
const MY_TEA_AT := Vector3(0.02, 0, 0.44)
const THEIR_TEA_AT := Vector3(-0.3, 0, -0.3)
const TEA_ZOOM := 1.4

var _pieces := GamePieces.new()
var _room := TableRoom.new(_pieces.paint, true)
var _things := Node3D.new()
var _who := ""


func _ready() -> void:
	super()
	_world.add_child(_room)
	_world.add_child(_things)
	_look(EYE, LOOK_AT, SEEN_WIDTH)


func show_cups(count: int) -> void:
	_room.show_cups(count)


## Usually it is always the same one who waits with a game.
func show_game(game: String, who := "") -> void:
	for thing in _things.get_children():
		thing.queue_free()
	_who = who if who else WHO[game]
	_room.seat(_who, true)
	if who.is_empty():
		_lay(GamePieces.tea(), Vector3(0.54 if game == TableRecords.TAWLA else -0.44, 0, -0.24), 0.0, 1.25)
	match game:
		TableRecords.DOMINO:
			_lay_tiles()
		TableRecords.TAWLA:
			_lay_board()
		_:
			_lay_cards()


## The one across is pleased, or not. Whoever won a cup sees it in front of them.
func show_end(is_won: bool, has_cup: bool) -> void:
	if not is_won:
		_room.act(PersonMoves.Act.CLAP if _who == WHO[TableRecords.CARDS] else PersonMoves.Act.CHEER, LONG)
	if has_cup:
		_lay(GamePieces.cup(), CUP_AT, 0.3, 0.9)


## Whoever won has a hot glass in front of them, and the other one an empty one.
func show_tea(is_won: bool) -> void:
	for is_mine: bool in [true, false]:
		var glass := TeaGlass.new()
		glass.fill(1.0 if is_mine == is_won else 0.0)
		_put(_things, glass, MY_TEA_AT if is_mine else THEIR_TEA_AT, 0.0, TEA_ZOOM)


func say(seconds: float) -> void:
	_room.say(seconds)


func _lay(mesh: Mesh, at: Vector3, turn := 0.0, zoom := 1.0) -> void:
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	_put(_things, thing, at, turn, zoom)


func _lay_tiles() -> void:
	_lay(_pieces.domino_box(), Vector3(0.34, 0, -0.22), -0.3, 1.15)
	for tile in TILES:
		var mesh := _pieces.hidden_tile() if tile[0] < 0 else _pieces.tile(Vector2i(tile[0], tile[1]))
		_lay(mesh, Vector3(tile[2], 0, tile[3]), tile[4], TILE_ZOOM)


func _lay_board() -> void:
	_lay(_pieces.board(), BOARD_AT, 0.0, BOARD_ZOOM)
	var start := Tawla.set_up(Tawla.Kind.ORDINARY)
	for player in 2:
		for point in range(1, Tawla.BAR):
			for i in start.pieces[player][point]:
				var on_board := point if player == 0 else Tawla.across(point)
				_lay(_pieces.piece(player == 0), BOARD_AT + GamePieces.point(on_board, i) * BOARD_ZOOM, i, BOARD_ZOOM)
	for i in 2:
		var die := MeshInstance3D.new()
		die.mesh = _pieces.die()
		die.basis = Basis(Vector3.UP, 0.4 - i * 0.9) * GamePieces.die_showing(6 - i) * Basis.from_scale(Vector3.ONE * 1.2)
		die.position = Vector3(0.17 + i * 0.09, 0.012 + GamePieces.DIE * 0.6, 0.03 + i * 0.07)
		_things.add_child(die)


func _lay_cards() -> void:
	for i in 9:
		_lay(_pieces.card(), Vector3(-0.3, i * 0.003, 0.1), 0.2 + i * 0.02, 1.25)
	for i in FAN.size():
		_lay(_pieces.card(FAN[i]), Vector3(0.02 + i * 0.085, 0.002 + i * 0.003, 0.2 + absi(i - 2) * 0.016), 0.28 - i * 0.14, 1.35)
	for i in BEHIND.size():
		_lay(_pieces.card(BEHIND[i]), Vector3(-0.06 + i * 0.2, 0, -0.16 + i % 2 * 0.03), 0.3 - i * 0.4, 1.15)
