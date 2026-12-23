class_name ShopSystem
extends RefCounted
## กฎร้านชั้น 5 (ไม่เก็บสถานะ RunManager เป็นคนถือ)

const ITEM_IDS := ["boss_intel", "max_hp", "atk", "start_shield"]


## HP ที่ได้จริงจากการพักฟรีตอนเข้าร้าน
static func heal_amount(run: RunState) -> int:
	var full := ceili(run.hero_max_hp * float(GameData.RUN.shop_heal_ratio) - 0.000001)
	return mini(full, run.hero_max_hp - run.hero_hp)


## สกิล Lv.2 [{"id", "level", "sold"}] ไม่ซ้ำกัน ไม่มีใบที่ถืออยู่เลเวลสูงสุด
static func roll_offers(run: RunState, rng: GameRng) -> Array[Dictionary]:
	var out := DraftSystem.roll_offers(run, rng, int(GameData.SHOP.skill_lv2.count), 0)
	for offer in out:
		offer.level = int(GameData.SHOP.skill_lv2.level)
		offer["sold"] = false
	return out


static func is_bought(run: RunState, item_id: String) -> bool:
	return item_id in run.status_bought


static func buy_item(run: RunState, item_id: String) -> bool:
	if not item_id in ITEM_IDS or is_bought(run, item_id):
		return false
	var item: Dictionary = GameData.SHOP[item_id]
	if run.gold < int(item.price):
		return false
	run.gold -= int(item.price)
	run.status_bought.append(item_id)
	match item_id:
		"boss_intel":
			run.boss_intel_bought = true
			BossScout.reveal_all(run)
		"max_hp":
			run.hero_max_hp += int(item.max_hp)
			run.hero_hp = mini(run.hero_max_hp, run.hero_hp + int(item.heal))
		"atk":
			run.hero_atk += int(item.atk)
	return true


## ผลแบบเดียวกับ DraftSystem.take หักทองเฉพาะตอนได้สกิลจริง
static func buy_skill(run: RunState, offer: Dictionary, replace_slot: int = -1) -> String:
	var price := int(GameData.SHOP.skill_lv2.price)
	if offer.sold or run.gold < price:
		return ""
	var level := DraftSystem.resulting_level(run, offer)
	var result := DraftSystem.take(run, offer, replace_slot)
	if result != "" and result != "needs_choice":
		run.gold -= price
		offer.sold = true
		# เลเวลที่ได้จริง ให้การ์ดที่ขายแล้วแสดงถูก
		offer["got_level"] = level
	return result


static func start_shield(run: RunState) -> int:
	return int(GameData.SHOP.start_shield.shield) if is_bought(run, "start_shield") else 0
