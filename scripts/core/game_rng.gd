class_name GameRng
extends RefCounted
## ตัวสุ่มเดียวของเกม กำหนด seed ได้เพื่อเล่นซ้ำผลเดิม

var seed_used: int
var _rng := RandomNumberGenerator.new()


## seed_value < 0 = สุ่ม seed ใหม่
func _init(seed_value: int = -1) -> void:
	if seed_value < 0:
		_rng.randomize()
		# เลขบวกสั้น ๆ เพื่อเอาไปใส่ --seed= เล่นซ้ำได้ (ค่าติดลบแปลว่าสุ่ม)
		seed_used = _rng.randi()
		_rng.seed = seed_used
	else:
		seed_used = seed_value
		_rng.seed = seed_value


func chance(probability: float) -> bool:
	return _rng.randf() < probability


func range_int(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


func pick(items: Array) -> Variant:
	return items[_rng.randi_range(0, items.size() - 1)]


## คืนสำเนาที่สลับลำดับแล้ว
func shuffled(items: Array) -> Array:
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out
