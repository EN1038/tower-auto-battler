class_name MetaProgress
extends RefCounted
## ความคืบหน้าถาวร: Soul Shard ต้นไม้ ฮีโร่ที่ปลด และภาษา เก็บเป็น JSON ธรรมดา

const DEFAULT_PATH := "user://meta_save.json"
const SAVE_VERSION := 1

## "" = ไม่บันทึก (ชุดตรวจ)
var path: String = ""
var shards: int = 0
var shards_total: int = 0
## {"MT-02": 1}
var nodes: Dictionary = {}
var rogue_unlocked: bool = false
var last_hero: String = GameData.DEFAULT_HERO
var shop_reached: bool = false
## จำนวนครั้งที่ชนะบอสแต่ละตัว
var boss_wins: Dictionary = {}
var runs: int = 0
var demo_end_seen: bool = false
## "" = ยังไม่เคยเลือก ใช้ภาษาเครื่อง
var language: String = ""


static func load_from(file_path: String) -> MetaProgress:
	var m := MetaProgress.new()
	m.path = file_path
	if not FileAccess.file_exists(file_path):
		return m
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		m._set_aside()
		return m
	m._read(json.data)
	return m


func save() -> void:
	if path == "":
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("บันทึกความคืบหน้าไม่ได้: %s" % path)
		return
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION, "shards": shards, "shards_total": shards_total, "nodes": nodes,
		"rogue_unlocked": rogue_unlocked, "last_hero": last_hero, "shop_reached": shop_reached,
		"boss_wins": boss_wins, "runs": runs, "demo_end_seen": demo_end_seen, "language": language,
	}, "\t"))


## ล้างทุกอย่างยกเว้นภาษา
func reset() -> void:
	shards = 0
	shards_total = 0
	nodes = {}
	rogue_unlocked = false
	last_hero = GameData.DEFAULT_HERO
	shop_reached = false
	boss_wins = {}
	runs = 0
	demo_end_seen = false
	save()


# ---------- ต้นไม้ ----------

func level(id: String) -> int:
	return int(nodes.get(id, 0))


func is_maxed(id: String) -> bool:
	return level(id) >= GameData.META[id].cost.size()


func has_needed(id: String) -> bool:
	var needs: String = GameData.META[id].needs
	return needs == "" or level(needs) > 0


## ราคาระดับถัดไป (0 = เต็มแล้ว)
func next_cost(id: String) -> int:
	return 0 if is_maxed(id) else int(GameData.META[id].cost[level(id)])


func can_buy(id: String) -> bool:
	return not is_maxed(id) and has_needed(id) and shards >= next_cost(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	shards -= next_cost(id)
	nodes[id] = level(id) + 1
	if id == "MT-08":
		rogue_unlocked = true
	save()
	return true


## สัดส่วนของต้นไม้ที่ปลดแล้ว คิดตามราคา (0-1)
func tree_ratio() -> float:
	var done := 0
	var total := 0
	for id: String in GameData.META:
		var cost: Array = GameData.META[id].cost
		for i in cost.size():
			total += int(cost[i])
			done += int(cost[i]) if i < level(id) else 0
	return float(done) / total


func is_hero_unlocked(id: String) -> bool:
	return id != "rogue" or rogue_unlocked


func select_hero(id: String) -> void:
	last_hero = id
	save()


# ---------- จบรอบ ----------

## รายได้ที่ไม่รวมโบนัสครั้งแรก
static func run_shards(m: RunManager) -> Dictionary:
	return {
		"floors": m.floors_cleared * int(GameData.SHARDS.per_floor),
		"reach_boss": int(GameData.SHARDS.reach_boss) if m.run.floor == int(GameData.RUN.last_floor) else 0,
		"boss_win": int(GameData.SHARDS.boss_win) if m.won else 0,
	}


## เรียกครั้งเดียวต่อรอบ คืนรายละเอียดรายได้ + "total" และ "rogue_unlocked" (เพิ่งปลดในรอบนี้)
func finish_run(m: RunManager) -> Dictionary:
	var gain := run_shards(m)
	var boss_id := m.run.rolled_boss_id
	gain["first_shop"] = int(GameData.SHARDS.first_shop) if not shop_reached and m.run.floor >= int(GameData.RUN.shop_floor) else 0
	gain["first_boss"] = int(GameData.SHARDS.first_boss) if m.won and not boss_wins.has(boss_id) else 0
	var total := 0
	for part: int in gain.values():
		total += part
	shop_reached = shop_reached or m.run.floor >= int(GameData.RUN.shop_floor)
	if m.won:
		boss_wins[boss_id] = int(boss_wins.get(boss_id, 0)) + 1
	runs += 1
	shards += total
	shards_total += total
	gain["total"] = total
	gain["rogue_unlocked"] = not rogue_unlocked and m.floors_cleared >= int(GameData.RUN.shop_floor)
	if gain.rogue_unlocked:
		# ผ่านชั้น 5 = ได้ MT-08 โดยไม่เสีย Shard
		rogue_unlocked = true
		nodes["MT-08"] = 1
	save()
	return gain


func total_wins() -> int:
	var out := 0
	for n: int in boss_wins.values():
		out += n
	return out


## ถึงเวลาแสดงหน้าจบ Demo (ครั้งเดียว)
func demo_end_due() -> bool:
	return not demo_end_seen and (runs >= int(GameData.DEMO.runs) or boss_wins.size() >= GameData.BOSSES.size())


# ---------- ไฟล์ ----------

## JSON คืนตัวเลขเป็น float และค่าอาจผิดชนิด จึงอ่านทีละช่อง
func _read(data: Dictionary) -> void:
	shards = _int(data, "shards")
	shards_total = _int(data, "shards_total")
	runs = _int(data, "runs")
	shop_reached = data.get("shop_reached") == true
	demo_end_seen = data.get("demo_end_seen") == true
	var saved: Variant = data.get("nodes")
	if saved is Dictionary:
		for id: String in GameData.META:
			var value := clampi(_int(saved, id), 0, GameData.META[id].cost.size())
			if value > 0:
				nodes[id] = value
	rogue_unlocked = data.get("rogue_unlocked") == true or level("MT-08") > 0
	var wins: Variant = data.get("boss_wins")
	if wins is Dictionary:
		for id: String in GameData.BOSSES:
			if _int(wins, id) > 0:
				boss_wins[id] = _int(wins, id)
	var hero: Variant = data.get("last_hero")
	if hero is String and GameData.HEROES.has(hero) and is_hero_unlocked(hero):
		last_hero = hero
	var lang: Variant = data.get("language")
	if lang is String and lang in Loc.LANGUAGES:
		language = lang


static func _int(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key, 0)
	return maxi(0, int(value)) if value is float or value is int else 0


## ไฟล์อ่านไม่ได้: เก็บของเดิมไว้เป็น .bak.json แล้วเริ่มใหม่
func _set_aside() -> void:
	var backup := path.get_basename() + ".bak.json"
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	DirAccess.rename_absolute(path, backup)
	push_warning("ไฟล์เซฟอ่านไม่ได้ ย้ายไป %s" % backup)
