class_name Party
extends RefCounted
## What goes on at a big night while the drinks are served: who performs when, the moment
## everybody waits for, and the joy that decides how the night goes.
##
## It is part of a [Shift], which calls [method step]. The player takes part with [method join]
## and [method finish_moment].

signal part_started(part: Dictionary)
signal part_ended(part: Dictionary)
## Only when there is a match.
signal goal_scored(is_ours: bool)

## Somebody performs, one side of a match attacks, the height of the night, and the end of it.
const ACT := "act"
const ATTACK := "attack"
const MOMENT := "moment"
const DANCE := "dance"
## Joy that earns one, two and three stars, out of 100.
const STARS: Array[int] = [50, 72, 90]
## When something starts and how long it lasts, as parts of the night.
const ACT_LENGTH := 0.22
const ACTS_AT: Array[Array] = [[], [0.27], [0.12, 0.44]]
const ATTACKS_AT: Array[float] = [0.12, 0.44]
const MOMENT_AT := 0.73
const DANCE_AT := 0.77
## When the fans of both sides get at each other. It is over before the next thing starts.
const QUARRELS_AT: Array[float] = [0.35, 0.63]

const JOY_AT_FIRST := 8.0
## What a served order brings when the guests are happy, and the part of it when they are not.
const JOY_OF_ORDER := 1.35
const SULKY_PART := 0.4
const JOY_OF_JOINING := 0.75
## A match is fun anyway, whether the player shouts or not.
const JOY_OF_SHOUTING := 0.4
## Joining in counts this many times for each act.
const MOST_JOINS := 12
const JOY_OF_MOMENT := 18.0
## Somebody who gets what they hoped for is this much happier about it.
const LOVED := 1.5
const LOST_GUEST := -6.0
const SULKING_GUEST := -3.0
const OUR_GOAL := 4.0
## So much of the cheering an attack needs to end with a goal of ours.
const CHEERS_FOR_GOAL := 8
const MOMENT_FOR_GOAL := 0.6
const PEACE := 2.0
const FIGHT := -10.0

var plan: PartyPlan
## The party and the acts as they are in the packs.
var about: Dictionary
var acts: Dictionary
## From 0 to 100.
var joy := JOY_AT_FIRST
## The goals of our side and of the others.
var goals := Vector2i.ZERO
## What goes on now: {kind, id, at, until}, or nothing.
var now: Dictionary = {}
var joins := 0

var _programme: Array[Dictionary] = []
var _share := 0.0


func _init(from: PartyPlan, content: PackContent) -> void:
	plan = from
	about = content.parties[plan.id]
	for pick in plan.picks:
		if content.acts.has(pick):
			acts[pick] = content.acts[pick]
			if acts[pick].get("is_extra", false):
				_enjoy(_joy_of(pick))
	if is_match():
		_plan_parts(ATTACK, ["first", "second"], ATTACKS_AT)
	else:
		var performers := plan.performers(acts)
		_plan_parts(ACT, performers, ACTS_AT[mini(performers.size(), PartyPlan.MOST_ACTS)])
	_programme.append({"kind": MOMENT, "id": "", "at": MOMENT_AT, "until": INF})
	_programme.append({"kind": DANCE, "id": "", "at": DANCE_AT, "until": INF})


func is_match() -> bool:
	return about.has("match")


## Does something the player paid for have this, such as "is_calm"?
func has(what: String) -> bool:
	return acts.values().any(func(act: Dictionary) -> bool: return act.get(what, false))


## [param share] is how much of the night is over, from 0 to 1.
func step(share: float) -> void:
	var gone := share - _share
	_share = share
	if now.get("kind") == ACT:
		_enjoy(_joy_of(now.id) * gone / ACT_LENGTH)
	# Nothing else happens before the moment was there.
	if now and now.kind != MOMENT and share >= now.until:
		_end_part()
	if now.is_empty() and _programme and share >= _programme[0].at:
		now = _programme.pop_front()
		joins = 0
		part_started.emit(now)


func can_join() -> bool:
	return now.get("kind") in [ACT, ATTACK, DANCE] and joins < MOST_JOINS


## The player claps, throws something or shouts along. Returns false if there is nothing to join.
func join() -> bool:
	if not can_join():
		return false
	joins += 1
	_enjoy((JOY_OF_SHOUTING if is_match() else JOY_OF_JOINING) * (2.0 if has("is_loud") else 1.0))
	return true


## The player's part in the height of the night. [param score] is from 0 to 1.
func finish_moment(score: float) -> void:
	if now.get("kind") != MOMENT:
		return
	_enjoy(JOY_OF_MOMENT * clampf(score, 0.0, 1.0))
	if is_match():
		_score(score >= MOMENT_FOR_GOAL)
	_end_part()


## An order arrived. [param mood] is how patient they still were, from 0 to 1.
func serve(mood: float) -> void:
	_enjoy(JOY_OF_ORDER * lerpf(SULKY_PART, 1.0, mood))


func lose_guest(was_served: bool) -> void:
	_enjoy(SULKING_GUEST if was_served else LOST_GUEST)


func end_quarrel(is_calmed: bool) -> void:
	_enjoy(PEACE if is_calmed else FIGHT)


func stars() -> int:
	return STARS.filter(func(wanted: int) -> bool: return joy >= wanted).size()


func _plan_parts(kind: String, ids: Array, starts: Array) -> void:
	for i in starts.size():
		_programme.append({"kind": kind, "id": ids[i], "at": starts[i], "until": starts[i] + ACT_LENGTH})


func _end_part() -> void:
	var over := now
	now = {}
	if over.kind == ATTACK:
		_score(joins * (2 if has("is_loud") else 1) >= CHEERS_FOR_GOAL)
	part_ended.emit(over)


func _score(is_ours: bool) -> void:
	goals += Vector2i(1, 0) if is_ours else Vector2i(0, 1)
	if is_ours:
		_enjoy(OUR_GOAL)
	goal_scored.emit(is_ours)


func _joy_of(act: String) -> float:
	return acts[act].joy * (LOVED if about.get("loves") == act else 1.0)


func _enjoy(more: float) -> void:
	joy = clampf(joy + more, 0.0, 100.0)
