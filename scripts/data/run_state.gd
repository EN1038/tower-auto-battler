class_name RunState
extends Resource

@export var hero_id: String = GameData.DEFAULT_HERO
## ระดับ Node ถาวรที่ใช้ในรอบนี้ {"MT-01": 1}
@export var meta: Dictionary = {}
## สกิล Rare อยู่ในพูลของรอบนี้หรือไม่ (MT-06)
@export var rare_pool_unlocked: bool = false
@warning_ignore("shadowed_global_identifier")
@export var floor: int = 1
@export var hero_hp: int
@export var hero_max_hp: int
@export var hero_atk: int
@export var gold: int = 0
## ช่องละ {"id": String, "level": int} หรือ {} ถ้าว่าง
@export var queue: Array[Dictionary] = []
@export var passives: Array[Dictionary] = []
@export var status_bought: Array[String] = []
@export var rolled_boss_id: String
@export var boss_intel_bought: bool = false
## คิวบอสชั้น 10 ช่องที่เปิดแล้ว / ถูกตัดกำลัง (v0.2)
@export var boss_slots_revealed: Array[bool] = [false, false, false, false]
@export var boss_slots_sabotaged: Array[bool] = [false, false, false, false]
## จำนวนครั้งที่ซื้อในแคมป์ (ตัดกำลังดู sabotage_count)
@export var camp_upgrades: int = 0
@export var camp_heals: int = 0
## จำนวนครั้งที่เข้าประตูยาก
@export var hard_doors: int = 0
@export var clash_wins: Dictionary = {"shatter": 0, "deflect": 0, "interrupt": 0}
@export var speed_multiplier: float = 1.0


## ผลรวมของ Node ถาวร (ระดับ × ค่าต่อระดับ)
func meta_value(id: String) -> int:
	return int(meta.get(id, 0)) * int(GameData.META[id].value)


func sabotage_count() -> int:
	return boss_slots_sabotaged.count(true)


static func create_new(rng: GameRng, hero: String = GameData.DEFAULT_HERO, nodes: Dictionary = {}) -> RunState:
	var s := RunState.new()
	var data := GameData.hero(hero)
	s.hero_id = hero
	s.meta = nodes.duplicate()
	s.rare_pool_unlocked = s.meta_value("MT-06") > 0
	s.gold = s.meta_value("MT-04")
	s.hero_max_hp = data.max_hp + s.meta_value("MT-02")
	s.hero_hp = s.hero_max_hp
	s.hero_atk = data.atk
	for i in int(GameData.HERO.queue_slots):
		s.queue.append({})
	for i in int(GameData.HERO.passive_slots):
		s.passives.append({})
	for i in data.queue.size():
		s.queue[i] = {"id": data.queue[i], "level": 1}
	s.rolled_boss_id = rng.pick(GameData.BOSSES.keys())
	return s
