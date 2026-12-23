class_name RunManager
extends RefCounted
## ลูปรอบ 10 ชั้น: สถานะ ประตู รางวัล ทอง (ตรรกะล้วน ไม่มีโหนด)

enum State { RUN_START, DOOR_SELECT, FIGHTING, REWARD, SHOP, CAMP, BOSS_PREP, RUN_RESULT }

signal state_changed(state: State)

const QUEUE_EDIT_STATES := [State.DOOR_SELECT, State.SHOP, State.CAMP, State.BOSS_PREP]

var run: RunState
var rng: GameRng
var state: State = State.RUN_START
var door: String = "normal"
## ช่องละ {"id", "level"} level = เลเวลบนการ์ด
var draft_offers: Array[Dictionary] = []
var rerolls_done: int = 0
## ช่องบอสที่เพิ่งเปิดจากประตูยากของไฟต์ล่าสุด
var scouted_slots: Array[int] = []
var won: bool = false
## ชั้นที่ผ่านแล้วในรอบนี้ (รวมร้าน ไม่รวมบอส)
var floors_cleared: int = 0
## สกิล Lv.2 ในร้าน ช่องละ {"id", "level", "sold"}
var shop_offers: Array[Dictionary] = []
var shop_rerolls: int = 0
## HP ที่ได้จากการพักฟรีตอนเข้าร้าน
var shop_healed: int = 0

## เวลาเล่นจริง (หน้าจอหลักเป็นคนเดินนาฬิกา)
var clock := PlayClock.new()

var _start_msec: int = 0
var _end_msec: int = -1


## seed_value < 0 = สุ่ม / meta = ระดับ Node ที่ปลดแล้ว {"MT-01": 1}
func start_run(seed_value: int = -1, hero_id: String = GameData.DEFAULT_HERO, meta: Dictionary = {}) -> void:
	rng = GameRng.new(seed_value)
	run = RunState.create_new(rng, hero_id, meta)
	for i in run.meta_value("MT-03"):
		BossScout.reveal_random(run, rng)
	floors_cleared = 0
	door = "normal"
	draft_offers.clear()
	rerolls_done = 0
	scouted_slots.clear()
	won = false
	shop_offers.clear()
	shop_rerolls = 0
	shop_healed = 0
	clock.reset()
	_start_msec = Time.get_ticks_msec()
	_end_msec = -1
	_set_state(State.RUN_START)
	_set_state(State.DOOR_SELECT)


## เวลาตั้งแต่เริ่มรอบ รวมตอนพักจอ (วินาที) หยุดนับเมื่อจบรอบ
func play_time() -> float:
	var now := _end_msec if _end_msec >= 0 else Time.get_ticks_msec()
	return (now - _start_msec) / 1000.0


func choose_door(choice: String) -> bool:
	if state != State.DOOR_SELECT or not choice in DoorSystem.DOORS:
		return false
	door = choice
	run.hard_doors += int(choice == "hard")
	_set_state(State.FIGHTING)
	return true


func start_boss() -> bool:
	if state != State.BOSS_PREP:
		return false
	_set_state(State.FIGHTING)
	return true


## ยอมแพ้กลางรอบ นับเฉพาะชั้นที่ผ่านแล้ว
func abandon() -> bool:
	if state in [State.RUN_START, State.FIGHTING, State.RUN_RESULT]:
		return false
	_end_run(false)
	return true


func current_enemies() -> Array[EnemyData]:
	if run.floor == int(GameData.RUN.last_floor):
		return BossScout.enemies(run)
	if not GameData.FLOORS.has(run.floor):
		return []
	return GameData.floor_enemies(run.floor, door)


func finish_fight(victory: bool, hero_hp: int, clash_wins: Dictionary = {}) -> void:
	if state != State.FIGHTING:
		return
	for kind: String in clash_wins:
		run.clash_wins[kind] += int(clash_wins[kind])
	run.hero_hp = clampi(hero_hp, 0, run.hero_max_hp)
	if not victory or run.floor == int(GameData.RUN.last_floor):
		_end_run(victory)
		return
	floors_cleared += 1
	run.gold += int(GameData.FLOORS[run.floor][door].gold)
	rerolls_done = 0
	_scout()
	_roll_draft()
	_set_state(State.REWARD)


## MT-01: ครั้งแรกของแต่ละหน้าฟรี แล้วเริ่มนับราคาจากขั้นแรก
func reroll_price() -> int:
	var free := run.meta_value("MT-01")
	return 0 if rerolls_done < free else GameData.reroll_price(GameData.REROLL_DRAFT, rerolls_done - free)


func reroll_draft() -> bool:
	if state != State.REWARD or run.gold < reroll_price():
		return false
	run.gold -= reroll_price()
	rerolls_done += 1
	_roll_draft()
	return true


func take_offer(index: int, replace_slot: int = -1) -> String:
	if state != State.REWARD or index < 0 or index >= draft_offers.size():
		return ""
	var result := DraftSystem.take(run, draft_offers[index], replace_slot)
	if result != "" and result != "needs_choice":
		_complete_reward()
	return result


## ทิ้งได้เฉพาะสกิลใหม่ที่ช่องประเภทนั้นเต็ม
func discard_offer(index: int) -> bool:
	if state != State.REWARD or index < 0 or index >= draft_offers.size():
		return false
	if not DraftSystem.is_blocked(run, draft_offers[index].id):
		return false
	run.gold += int(GameData.RUN.discard_gold)
	_complete_reward()
	return true


## HP ที่จะได้จริงถ้าเลือกฟื้นฟู
func heal_amount() -> int:
	var full := ceili(run.hero_max_hp * float(GameData.RUN.reward_heal_ratio) - 0.000001)
	return mini(full, run.hero_max_hp - run.hero_hp)


func choose_heal() -> bool:
	if state != State.REWARD:
		return false
	run.hero_hp += heal_amount()
	_complete_reward()
	return true


func buy_item(item_id: String) -> bool:
	return state == State.SHOP and ShopSystem.buy_item(run, item_id)


## คืนผลแบบ take_offer / "needs_choice" ยังไม่หักทอง
func buy_skill(index: int, replace_slot: int = -1) -> String:
	if state != State.SHOP or index < 0 or index >= shop_offers.size():
		return ""
	return ShopSystem.buy_skill(run, shop_offers[index], replace_slot)


func shop_reroll_price() -> int:
	return GameData.reroll_price(GameData.REROLL_SHOP, shop_rerolls)


func reroll_shop() -> bool:
	if state != State.SHOP or run.gold < shop_reroll_price():
		return false
	run.gold -= shop_reroll_price()
	shop_rerolls += 1
	shop_offers = ShopSystem.roll_offers(run, rng)
	return true


## โล่เริ่มไฟต์จากของร้าน
func hero_start_shield() -> int:
	return ShopSystem.start_shield(run)


func leave_shop() -> bool:
	if state != State.SHOP:
		return false
	floors_cleared += 1
	run.floor += 1
	_set_state(State.DOOR_SELECT)
	return true


func camp_upgrade(skill_id: String) -> bool:
	return state == State.CAMP and CampSystem.upgrade(run, skill_id)


func camp_sabotage(slot: int) -> bool:
	return state == State.CAMP and CampSystem.sabotage(run, slot)


func camp_heal() -> bool:
	return state == State.CAMP and CampSystem.heal(run)


## เข้าแคมป์ตอน run.floor เป็นชั้นถัดไปแล้ว
func leave_camp() -> bool:
	if state != State.CAMP:
		return false
	_set_state(State.DOOR_SELECT)
	return true


func swap_queue(a: int, b: int) -> bool:
	if not state in QUEUE_EDIT_STATES:
		return false
	if a < 0 or b < 0 or a >= run.queue.size() or b >= run.queue.size():
		return false
	var tmp := run.queue[a]
	run.queue[a] = run.queue[b]
	run.queue[b] = tmp
	return true


func _end_run(victory: bool) -> void:
	won = victory
	_end_msec = Time.get_ticks_msec()
	_set_state(State.RUN_RESULT)


func _scout() -> void:
	scouted_slots.clear()
	if door != "hard":
		return
	for i in int(GameData.SCOUT.slots_per_hard_door):
		var slot := BossScout.reveal_random(run, rng)
		if slot >= 0:
			scouted_slots.append(slot)


func _roll_draft() -> void:
	var high := int(GameData.RUN.hard_draft_min_count) if door == "hard" else 0
	draft_offers = DraftSystem.roll_offers(run, rng, int(GameData.RUN.draft_choices), high)


func _complete_reward() -> void:
	draft_offers.clear()
	run.floor += 1
	if run.floor == int(GameData.RUN.shop_floor):
		_enter_shop()
		_set_state(State.SHOP)
	elif run.floor == int(GameData.RUN.last_floor):
		_set_state(State.BOSS_PREP)
	elif run.floor == int(GameData.CAMP.after_floor) + 1:
		_set_state(State.CAMP)
	else:
		_set_state(State.DOOR_SELECT)


func _enter_shop() -> void:
	shop_healed = ShopSystem.heal_amount(run)
	run.hero_hp += shop_healed
	shop_rerolls = 0
	shop_offers = ShopSystem.roll_offers(run, rng)


func _set_state(next: State) -> void:
	state = next
	state_changed.emit(next)
