class_name Guest
extends RefCounted
## A party at one table. One of them orders and pays for all.

## ARRIVING: walking in. WAITING: nobody took the order. ORDERED: it is on its way.
## DRINKING, then PAYING: they want the bill.
enum State { ARRIVING, WAITING, ORDERED, DRINKING, PAYING }

var id := 0
var who := ""
var friends: PackedStringArray = []
## One drink for each of them.
var drinks: PackedStringArray = []
var state := State.ARRIVING
## Seconds left before they walk out, and the most they had.
var patience := 0.0
var full_patience := 0.0
## Seconds until the present state ends by itself, for ARRIVING and DRINKING.
var time_left := 0.0
## Seconds spent waiting for this round.
var waited := 0.0
## Seconds since they asked for the bill.
var paying_for := 0.0
## Rounds they will still ask for.
var more_rounds := 0
var bill := 0
var tip := 0.0
## They want the drink poured by hand.
var wants_perfect := false
var is_vip := false
## Will change the order once it is taken.
var will_change_mind := false
## They were served at least once, so they pay even if they lose patience later.
var was_served := false


func mood() -> float:
	return clampf(patience / full_patience, 0.0, 1.0)


func is_waiting() -> bool:
	return state == State.WAITING or state == State.ORDERED
