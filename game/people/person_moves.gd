class_name PersonMoves
## How a body holds itself: the turn of every bone, in radians, for each thing it may be doing.
##
## Zero is standing straight with the arms down. Minus x swings an arm or a leg forward.

enum Bone { ROOT, SPINE, HEAD, PUPILS, LIDS, BROWS, JAW, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R }
## What the arms and the head are busy with, on top of standing, walking or sitting.
enum Act { NONE, WAIT, CALL, DRINK, CHAT, TALK, CLAP, HIP, FAN, GIVE, TRAY, WRITE, DRUM, DANCE, SING, BLOW, CHEER }

## How much lower the hips are on a chair.
const SEAT_DROP := 0.345
const STEPS_PER_METRE := 3.5
const STRIDE := 0.62


## Breathing and looking around.
static func stand(t: float) -> PackedVector3Array:
	var turns: PackedVector3Array = []
	turns.resize(Bone.size())
	var breath := sin(t * 1.7) * 0.02
	turns[Bone.SPINE] = Vector3(breath, 0, 0)
	turns[Bone.HEAD] = Vector3(sin(t * 0.6) * 0.03 - breath - 0.12, sin(t * 0.43) * 0.12, sin(t * 0.5) * 0.03)
	turns[Bone.ARM_L] = Vector3(0.05, 0, 0.14 + breath)
	turns[Bone.ARM_R] = Vector3(0.05, 0, -0.14 - breath)
	turns[Bone.FOREARM_L] = Vector3(-0.22, 0, 0)
	turns[Bone.FOREARM_R] = Vector3(-0.22, 0, 0)
	return turns


## One moment of a walk. [param phase] grows with the way walked, [param pace] is 0 to 1.
static func walk(turns: PackedVector3Array, phase: float, pace: float) -> void:
	var s := sin(phase)
	var c := cos(phase)
	var swing := STRIDE * pace
	turns[Bone.THIGH_L] = Vector3(-s * swing, 0, 0)
	turns[Bone.THIGH_R] = Vector3(s * swing, 0, 0)
	turns[Bone.SHIN_L] = Vector3(maxf(0, c) * pace, 0, 0)
	turns[Bone.SHIN_R] = Vector3(maxf(0, -c) * pace, 0, 0)
	turns[Bone.ARM_L] = Vector3(s * swing * 0.85, 0, 0.12)
	turns[Bone.ARM_R] = Vector3(-s * swing * 0.85, 0, -0.12)
	turns[Bone.FOREARM_L] = Vector3(-0.35 - maxf(0, -s) * 0.5 * pace, 0, 0)
	turns[Bone.FOREARM_R] = Vector3(-0.35 - maxf(0, s) * 0.5 * pace, 0, 0)
	turns[Bone.SPINE] = Vector3(0.07 * pace, s * 0.09, 0)
	turns[Bone.HEAD] = Vector3(-0.12, -s * 0.06, sin(phase * 2.0) * 0.02)
	turns[Bone.ROOT] = Vector3(0, 0, c * 0.025 * pace)


## [param part] is 0 standing and 1 seated. In between they lean forward for balance.
static func sit(turns: PackedVector3Array, part: float) -> void:
	for side: Array in [[Bone.THIGH_L, Bone.SHIN_L, 0.14], [Bone.THIGH_R, Bone.SHIN_R, -0.14]]:
		turns[side[0]] = turns[side[0]].lerp(Vector3(-1.44, side[2], 0), part)
		turns[side[1]] = turns[side[1]].lerp(Vector3(1.42, 0, 0), part)
	turns[Bone.SPINE].x += 0.04 * part + 0.5 * sin(PI * part)
	turns[Bone.HEAD].x -= 0.18 * part + 0.25 * sin(PI * part)


## Puts the arms and the head to work.
static func do(act: Act, turns: PackedVector3Array, t: float) -> void:
	match act:
		Act.WAIT:
			_arms(turns, Vector3(-0.75, 0, 0.22), Vector3(-0.85, 0, 0), Vector3(-0.75, 0, -0.22), Vector3(-0.85 + sin(t * 6.0) * 0.06, 0, 0))
		Act.CALL:
			_arms(turns, Vector3(-0.7, 0, 0.2), Vector3(-0.9, 0, 0), Vector3(-2.7, 0, -0.25), Vector3(-0.35 + sin(t * 9.0) * 0.28, 0, 0))
		Act.DRINK:
			var lift := smoothstep(0.3, 0.7, sin(t * 0.9) * 0.5 + 0.5)
			_arms(turns, Vector3(-0.6, 0, 0.25), Vector3(-0.9, 0, 0), Vector3(-0.6 - lift * 0.55, 0, -0.15),
				Vector3(-0.9 - lift * 1.15, 0.35 * lift, 0))
			turns[Bone.HEAD].x -= 0.12 * lift
		Act.CHAT:
			_arms(turns, Vector3(-0.55, 0, 0.15), Vector3(-0.8, 0, 0), Vector3(-0.6 + sin(t * 2.1) * 0.2, 0, -0.3),
				Vector3(-1.1 + sin(t * 3.3) * 0.3, 0, 0))
		Act.TALK:
			_arms(turns, Vector3(0.1, 0, 0.5), Vector3(-1.1, 0, -0.6), Vector3(-0.7 + sin(t * 2.3) * 0.25, 0, -0.35),
				Vector3(-1.2 + sin(t * 3.7) * 0.4, 0, 0))
			turns[Bone.HEAD] += Vector3(sin(t * 2.9) * 0.05, sin(t * 1.3) * 0.16, 0)
		Act.CLAP:
			var hit := absf(sin(t * 7.0)) * 0.4
			_arms(turns, Vector3(-1, -0.1, 0.18), Vector3(-0.95, 0, -0.35 - hit), Vector3(-1, 0.1, -0.18), Vector3(-0.95, 0, 0.35 + hit))
			turns[Bone.SPINE] += Vector3(0, sin(t * 3.5) * 0.08, sin(t * 3.5) * 0.05)
		Act.HIP:
			_arms(turns, Vector3(0.15, 0, 0.62), Vector3(-1.35, 0, -0.9), Vector3(-0.35, 0, -0.2), Vector3(-1.9 + sin(t * 3.0) * 0.12, 0, 0))
		Act.FAN:
			_right_arm(turns, Vector3(-0.9, 0.3, -0.2), Vector3(-0.8 + sin(t * 11.0) * 0.4, 0, 0))
			turns[Bone.SPINE].x = 0.3
		Act.GIVE:
			_left_arm(turns, Vector3(-1.15, 0, 0.05), Vector3(-0.35, 0, 0))
			turns[Bone.SPINE].x = 0.2
		Act.TRAY:
			_right_arm(turns, Vector3(-0.55, 0, -0.5), Vector3(-2.05, 0, 0.1))
		Act.WRITE:
			_arms(turns, Vector3(-0.55, 0, 0.1), Vector3(-1.25, 0, -0.5), Vector3(-0.55, 0, -0.1),
				Vector3(-1.25 + sin(t * 13.0) * 0.06, 0, 0.5 + sin(t * 9.0) * 0.05))
			turns[Bone.HEAD].x += 0.3
		Act.DRUM:
			var beat := sin(t * 10.4) * 0.3
			_arms(turns, Vector3(-0.75, 0, 0.3), Vector3(-1 + beat, 0, -0.5), Vector3(-0.75, 0, -0.3), Vector3(-1 - beat, 0, 0.5))
			turns[Bone.SPINE].z = sin(t * 5.2) * 0.07
		Act.DANCE:
			_dance(turns, t)
		Act.SING:
			# The right hand is on the microphone, the left one tells the story.
			_arms(turns, Vector3(-0.75 + sin(t * 1.3) * 0.35, 0, 0.55 + sin(t * 0.9) * 0.25), Vector3(-0.95 + sin(t * 1.7) * 0.3, 0, -0.1),
				Vector3(-0.95, 0.1, -0.12), Vector3(-1.25, 0, 0.42))
			turns[Bone.SPINE] += Vector3(-0.03, sin(t * 1.3) * 0.12, sin(t * 1.3) * 0.05)
			turns[Bone.HEAD] += Vector3(-0.06 + sin(t * 0.8) * 0.06, sin(t * 0.65) * 0.2, sin(t * 1.3) * 0.06)
		Act.BLOW:
			_arms(turns, Vector3(-1.05, 0, 0.28), Vector3(-1.3, 0, -0.55), Vector3(-1.05, 0, -0.28), Vector3(-1.1, 0, 0.55))
			turns[Bone.SPINE] = Vector3(-0.08, sin(t * 1.9) * 0.16, sin(t * 3.8) * 0.05)
			turns[Bone.HEAD] = Vector3(-0.16 + sin(t * 3.8) * 0.06, sin(t * 1.9) * 0.1, 0)
		Act.CHEER:
			var up := absf(sin(t * 5.5)) * 0.35
			_arms(turns, Vector3(-2.75 + up, 0, 0.3), Vector3(-0.35, 0, 0), Vector3(-2.75 + up, 0, -0.3), Vector3(-0.35, 0, 0))
			turns[Bone.HEAD].x -= 0.12


static func _dance(turns: PackedVector3Array, t: float) -> void:
	var s := sin(t * 5.2)
	_arms(turns, Vector3(-0.2, 0, 2.2 + s * 0.35), Vector3(-0.5, 0, 0.5 + s * 0.3), Vector3(-0.2, 0, -2.2 + s * 0.35),
		Vector3(-0.5, 0, -0.5 + s * 0.3))
	turns[Bone.SPINE] = Vector3(0.04, sin(t * 2.6) * 0.3, s * 0.1)
	turns[Bone.HEAD] = Vector3(-0.17, sin(t * 2.6) * 0.2, -s * 0.12)
	turns[Bone.THIGH_L] = Vector3(-maxf(0, s) * 0.5, 0, 0.06)
	turns[Bone.SHIN_L] = Vector3(maxf(0, s) * 0.8, 0, 0)
	turns[Bone.THIGH_R] = Vector3(-maxf(0, -s) * 0.5, 0, -0.06)
	turns[Bone.SHIN_R] = Vector3(maxf(0, -s) * 0.8, 0, 0)


static func _arms(turns: PackedVector3Array, arm_l: Vector3, forearm_l: Vector3, arm_r: Vector3, forearm_r: Vector3) -> void:
	_left_arm(turns, arm_l, forearm_l)
	_right_arm(turns, arm_r, forearm_r)


static func _left_arm(turns: PackedVector3Array, arm: Vector3, forearm: Vector3) -> void:
	turns[Bone.ARM_L] = arm
	turns[Bone.FOREARM_L] = forearm


static func _right_arm(turns: PackedVector3Array, arm: Vector3, forearm: Vector3) -> void:
	turns[Bone.ARM_R] = arm
	turns[Bone.FOREARM_R] = forearm
