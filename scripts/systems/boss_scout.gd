class_name BossScout
extends RefCounted
## คิวบอสชั้น 10: เปิดช่อง (Scout) และตัดกำลังช่อง (Sabotage)


## เปิดช่องที่ยังไม่เปิดแบบสุ่ม 1 ช่อง คืนหมายเลขช่อง หรือ -1 ถ้าเปิดครบแล้ว
static func reveal_random(run: RunState, rng: GameRng) -> int:
	var hidden := range(run.boss_slots_revealed.size()).filter(
			func(i: int) -> bool: return not run.boss_slots_revealed[i])
	if hidden.is_empty():
		return -1
	var slot: int = rng.pick(hidden)
	run.boss_slots_revealed[slot] = true
	return slot


static func reveal_all(run: RunState) -> void:
	run.boss_slots_revealed.fill(true)


## บอสของรอบสำหรับไฟต์จริง คิวรวมผลตัดกำลังแล้ว
static func enemies(run: RunState) -> Array[EnemyData]:
	return apply_sabotage(run, GameData.boss_enemies(run.rolled_boss_id))


static func apply_sabotage(run: RunState, bosses: Array[EnemyData]) -> Array[EnemyData]:
	for boss in bosses:
		for i in boss.queue.size():
			if run.boss_slots_sabotaged[i]:
				boss.queue[i] = sabotaged_move(boss.queue[i])
	return bosses


static func queue(run: RunState) -> Array[Dictionary]:
	return enemies(run)[0].queue


## ท่าหลังถูกตัดกำลัง (ไม่แก้ตัวต้นฉบับ) มี "sabotaged" ไว้ให้หน้าจอติดป้าย
static func sabotaged_move(move: Dictionary) -> Dictionary:
	var rule: Dictionary = GameData.SABOTAGE
	var out := move.duplicate()
	out["sabotaged"] = true
	match move.intent:
		EnemyData.Intent.GUARD:
			out.shield = floori(move.shield * rule.guard_shield_pct / 100.0)
		EnemyData.Intent.HEAVY:
			out.intent = EnemyData.Intent.STRIKE
			out.atk_pct = rule.heavy_to_strike_pct
		EnemyData.Intent.HEX:
			for key: String in ["poison", "curse_pct", "drain"]:
				if move.has(key):
					out[key] = maxi(int(rule.hex_min), floori(move[key] * rule.hex_pct / 100.0))
		EnemyData.Intent.STRIKE:
			out.atk_pct = move.atk_pct * rule.strike_damage_pct / 100.0
	return out
