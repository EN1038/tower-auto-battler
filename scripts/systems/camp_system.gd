class_name CampSystem
extends RefCounted
## กฎแคมป์ก่อนชั้น 8 (ไม่เก็บสถานะ RunManager เป็นคนถือ)


## ราคาหลังส่วนลด MT-05 (ปัดลง) / ตัดกำลังครั้งแรกฟรีถ้ามี MT-07
static func price(run: RunState, item: String) -> int:
	if item == "sabotage" and run.sabotage_count() < run.meta_value("MT-07"):
		return 0
	return floori(int(GameData.CAMP[item].price) * (100 - run.meta_value("MT-05")) / 100.0)


## สัดส่วนฟื้น HP รวมโบนัส MT-09 (%)
static func heal_pct(run: RunState) -> int:
	return roundi(float(GameData.CAMP.heal.ratio) * 100.0) + run.meta_value("MT-09")


static func can_upgrade(run: RunState, skill_id: String) -> bool:
	var level := DraftSystem.owned_level(run, skill_id)
	return level > 0 and level < GameData.skill(skill_id).max_level() and run.gold >= price(run, "upgrade")


static func upgrade(run: RunState, skill_id: String) -> bool:
	if not can_upgrade(run, skill_id):
		return false
	run.gold -= price(run, "upgrade")
	DraftSystem.take(run, {"id": skill_id, "level": 1})
	run.camp_upgrades += 1
	return true


static func can_sabotage(run: RunState, slot: int) -> bool:
	return slot >= 0 and slot < run.boss_slots_revealed.size() and run.boss_slots_revealed[slot] \
			and not run.boss_slots_sabotaged[slot] \
			and run.sabotage_count() < int(GameData.CAMP.sabotage.max_per_run) \
			and run.gold >= price(run, "sabotage")


static func sabotage(run: RunState, slot: int) -> bool:
	if not can_sabotage(run, slot):
		return false
	run.gold -= price(run, "sabotage")
	run.boss_slots_sabotaged[slot] = true
	return true


## HP ที่จะได้จริงถ้าซื้อฟื้นฟู
static func heal_amount(run: RunState) -> int:
	var full := ceili(run.hero_max_hp * heal_pct(run) / 100.0 - 0.000001)
	return mini(full, run.hero_max_hp - run.hero_hp)


static func can_heal(run: RunState) -> bool:
	return heal_amount(run) > 0 and run.gold >= price(run, "heal")


static func heal(run: RunState) -> bool:
	if not can_heal(run):
		return false
	run.gold -= price(run, "heal")
	run.hero_hp += heal_amount(run)
	run.camp_heals += 1
	return true
