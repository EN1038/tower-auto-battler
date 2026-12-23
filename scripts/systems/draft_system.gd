class_name DraftSystem
extends RefCounted
## สุ่มการ์ดสกิลและกฎช่อง (ใช้ซ้ำกับร้านใน Phase 4 ได้)


## คืน [{"id", "level"}] ไม่ซ้ำกัน high_count ใบ (สุ่มตำแหน่ง) เป็นเลเวลสูง
static func roll_offers(run: RunState, rng: GameRng, count: int, high_count: int) -> Array[Dictionary]:
	var pool: Array = GameData.draft_ids(run.rare_pool_unlocked).filter(
			func(id: String) -> bool: return owned_level(run, id) < GameData.skill(id).max_level())
	var picked: Array = _pick_weighted(rng, pool, count)
	var out: Array[Dictionary] = []
	for id: String in picked:
		out.append({"id": id, "level": int(GameData.RUN.normal_draft_level)})
	var positions: Array = rng.shuffled(range(out.size()))
	for i in mini(high_count, out.size()):
		out[positions[i]].level = int(GameData.RUN.hard_draft_level)
	return out


## หยิบทีละใบไม่ซ้ำ น้ำหนัก Rare เป็นครึ่งหนึ่งของ Common
static func _pick_weighted(rng: GameRng, pool: Array, count: int) -> Array:
	var left := pool.duplicate()
	var out := []
	while out.size() < count and not left.is_empty():
		var total := 0
		for id: String in left:
			total += _weight(id)
		var roll := rng.range_int(1, total)
		for id: String in left:
			roll -= _weight(id)
			if roll <= 0:
				out.append(id)
				left.erase(id)
				break
	return out


static func _weight(id: String) -> int:
	return int(GameData.RUN.rare_weight if GameData.skill(id).rarity == SkillData.Rarity.RARE else GameData.RUN.common_weight)


## ช่องคิวหรือถาด Passive ตามประเภทสกิล
static func slots_for(run: RunState, id: String) -> Array[Dictionary]:
	return run.queue if GameData.skill(id).type == SkillData.Type.ACTIVE else run.passives


static func owned_slot(run: RunState, id: String) -> int:
	var slots := slots_for(run, id)
	for i in slots.size():
		if slots[i].get("id", "") == id:
			return i
	return -1


## 0 = ยังไม่มี
static func owned_level(run: RunState, id: String) -> int:
	var i := owned_slot(run, id)
	return 0 if i < 0 else int(slots_for(run, id)[i].level)


static func empty_slot(run: RunState, id: String) -> int:
	return slots_for(run, id).find({})


## สกิลใหม่ที่ช่องประเภทนั้นเต็มแล้ว
static func is_blocked(run: RunState, id: String) -> bool:
	return owned_slot(run, id) < 0 and empty_slot(run, id) < 0


static func resulting_level(run: RunState, offer: Dictionary) -> int:
	var owned := owned_level(run, offer.id)
	if owned == 0:
		return offer.level
	return mini(owned + 1, GameData.skill(offer.id).max_level())


## คืน "placed" / "upgraded" / "replaced" / "needs_choice" หรือ "" ถ้าทำไม่ได้
static func take(run: RunState, offer: Dictionary, replace_slot: int = -1) -> String:
	var id: String = offer.id
	var slots := slots_for(run, id)
	var owned := owned_slot(run, id)
	if owned >= 0:
		if int(slots[owned].level) >= GameData.skill(id).max_level():
			return ""
		slots[owned] = {"id": id, "level": resulting_level(run, offer)}
		return "upgraded"
	var free := empty_slot(run, id)
	if free >= 0:
		slots[free] = {"id": id, "level": int(offer.level)}
		return "placed"
	if replace_slot == -1:
		return "needs_choice"
	if replace_slot < 0 or replace_slot >= slots.size():
		return ""
	slots[replace_slot] = {"id": id, "level": int(offer.level)}
	return "replaced"
