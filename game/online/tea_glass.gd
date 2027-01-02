class_name TeaGlass
extends Node3D
## A glass of tea that tells the time: full and steaming when a turn begins, cold and empty when it is
## over.

const ZOOM := 1.25
const STEPS := 16
const LOWEST := 0.04
## Below this it is cold.
const COLD := 0.3
const BOTTOM := 0.012
const HIGH := 0.07
const HOT_TEA := Color("8e2f14")
const COLD_TEA := Color("4a2a1c")
const STEAM := 0.06
const STEAM_AT := Vector3(0, 0.1, 0)
## The steam is made for a whole café. Here it rises from one glass, close by.
const STEAM_ZOOM := 0.35

var _tea := MeshInstance3D.new()
var _steam := Furniture.steam(STEAM, 0.5)
var _step := -1


func _init() -> void:
	var glass := MeshInstance3D.new()
	glass.mesh = _glass()
	add_child(glass)
	add_child(_tea)
	_steam.position = STEAM_AT
	_steam.scale = Vector3.ONE * STEAM_ZOOM
	_steam.local_coords = true
	add_child(_steam)
	fill(1.0)


## How much tea is left, from 0 to 1.
func fill(part: float) -> void:
	_steam.visible = part > COLD
	var step := ceili(part * STEPS)
	if step == _step:
		return
	_step = step
	var left := maxf(float(step) / STEPS, LOWEST)
	var height := HIGH * left
	var tea := CafePaint.drink(HOT_TEA if part > COLD else COLD_TEA)
	_tea.mesh = Shapes.new().cylinder(tea, 0.0195 + 0.006 * left, 0.02, height, Vector3(0, BOTTOM + height / 2.0, 0)).build()


static func _glass() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.lathe(CafePaint.tin, [Vector2(0.001, 0), Vector2(0.05, 0), Vector2(0.06, 0.006), Vector2(0.001, 0.006)], Vector3.ZERO, 1.0, 22)
	shapes.cylinder(CafePaint.glass, 0.031, 0.023, 0.092, Vector3(0, 0.054, 0), Vector3.ZERO, 22)
	return shapes.build()
