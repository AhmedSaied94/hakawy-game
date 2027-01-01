class_name Feel
## What the hand feels, in milliseconds: a push, a rest, a push, and so on. See Settings.buzz. And
## how hard the room shakes at the same time, from 0 to 1. See [method CafeView.shake].
##
## Anything shorter than about 25 is not felt on many phones.

const TAP: PackedInt32Array = [25]
const COINS: PackedInt32Array = [28, 50, 28]
const SERVED: PackedInt32Array = [32]
const BEAT: PackedInt32Array = [30]
const POURED: PackedInt32Array = [45]
const STAMP: PackedInt32Array = [70]
## Many orders in a row.
const RUN: PackedInt32Array = [30, 45, 40, 45, 55]
const TROUBLE: PackedInt32Array = [70, 60, 90]
const LOST: PackedInt32Array = [90, 60, 130]
const CRASH: PackedInt32Array = [60, 30, 170]
const SOLVED: PackedInt32Array = [35, 50, 60]
const WIN: PackedInt32Array = [40, 60, 40, 60, 180]

const SHAKES: Dictionary[String, float] = {
	"ball": 0.45, "goat": 0.35, "quarrel": 0.6, "dark": 0.35, "bus": 0.4, "wind": 0.4, "drum": 0.3,
}
## When nobody dealt with it in time.
const MISSED_SHAKES: Dictionary[String, float] = {"ball": 0.9, "cat": 0.6, "goat": 0.7, "inspector": 0.4, "quarrel": 1.0, "wind": 0.6}
const LEFT_SHAKE := 0.35
const DRUM_SHAKE := 0.3
