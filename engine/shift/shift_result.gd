class_name ShiftResult
extends RefCounted
## How a night went.

var is_won := false
## How happy the guests were, out of 100.
var joy := 0
var best_run := 0
var has_run_star := false
var has_joy_star := false
var money := 0
var tips := 0
var served := 0
var lost := 0


## None if the goal was missed. Otherwise one, and one more each for the run and the joy.
func stars() -> int:
	return 1 + int(has_run_star) + int(has_joy_star) if is_won else 0
