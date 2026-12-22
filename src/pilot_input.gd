class_name PilotInput
extends RefCounted

const NONE := -1
const RADIUS := 77.0
var steer_id: int = NONE
var mega_id: int = NONE
var mega := Vector2.ZERO
var mega_pressed: bool = false
var boost_id: int = NONE
var anchor := Vector2.ZERO
var finger := Vector2.ZERO
var course := Vector2.RIGHT
var center := Vector2.ZERO
var boost := Vector2.ZERO
var pause := Vector2.ZERO
var tap: bool = false
var marker: float = 0.0

func layout(safe: Rect2, midpoint: Vector2) -> void:
	center = midpoint
	boost = safe.end - Vector2(128, 120)
	mega = boost - Vector2(192,0)
	pause = Vector2(safe.end.x - 56, safe.position.y + 54)

func press(index: int, pos: Vector2) -> bool:
	if pos.distance_squared_to(pause) <= 46.0 * 46.0:
		return true
	if pos.distance_squared_to(mega) <= 90.0*90.0:
		if mega_id == NONE:
			mega_id = index
			mega_pressed = true
	elif pos.distance_squared_to(boost) <= 92.0 * 92.0:
		if boost_id == NONE:
			boost_id = index
	elif steer_id == NONE and (tap or pos.x < center.x):
		steer_id = index
		anchor = center if tap else pos
		drag(index, pos)
	return false

func drag(index: int, pos: Vector2) -> void:
	if steer_id != index:
		if steer_id != NONE:
			return
		if index == boost_id or index == mega_id:
			return
		if pos.distance_squared_to(boost) <= 92.0*92.0 or pos.distance_squared_to(mega) <= 90.0*90.0 or pos.distance_squared_to(pause) <= 46.0*46.0:
			return
		if not (tap or pos.x < center.x):
			return
		# A finger that kept dragging after a perk/pause release takes steering again.
		steer_id = index
		anchor = center if tap else pos
	var diff: Vector2 = pos - anchor
	finger = pos if tap else anchor + diff.limit_length(RADIUS)
	if diff.length_squared() > 36.0:
		course = diff.normalized()
		if tap:
			marker = 0.35

func release(index: int) -> void:
	if index == mega_id:
		mega_id = NONE
	if index == boost_id:
		boost_id = NONE
	if index == steer_id:
		steer_id = NONE

func cancel() -> void:
	steer_id = NONE
	boost_id = NONE
	marker = 0.0
	mega_id = NONE
	mega_pressed = false
