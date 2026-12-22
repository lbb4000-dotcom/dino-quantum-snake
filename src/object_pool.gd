class_name ObjectPool
extends RefCounted

var free_ids := PackedInt32Array()
var used := PackedByteArray()
var available: int = 0

func _init(capacity: int) -> void:
	free_ids.resize(capacity)
	used.resize(capacity)
	available = capacity
	for i: int in capacity:
		free_ids[i] = capacity - i - 1

func acquire() -> int:
	if available == 0:
		return -1
	available -= 1
	var index: int = free_ids[available]
	used[index] = 1
	return index

func release(index: int) -> bool:
	if index < 0 or index >= used.size() or not used[index]:
		return false
	used[index] = 0
	free_ids[available] = index
	available += 1
	return true
