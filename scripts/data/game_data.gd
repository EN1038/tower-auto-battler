class_name GameData
extends RefCounted
## ตารางข้อมูลและตัวเลขบาลานซ์ทั้งหมดของเกม แก้ตัวเลขที่ไฟล์นี้ที่เดียว
## ข้อความทั้งหมดอยู่ใน localization/strings.csv ชื่อคีย์สร้างจาก id เช่น P-A1 → SKILL_P_A1_NAME

const VERSION := "v0.3.1-demo"
## ไม่แตะเมาส์/ปุ่มนอกไฟต์นานเกินนี้ (วินาที) ถือว่าพักจอ ไม่นับเป็นเวลาเล่นจริง
const IDLE_LIMIT := 30.0

## ค่าที่ฮีโร่ทุกตัวใช้ร่วมกัน
const HERO := {"crit_mult": 1.5, "queue_slots": 4, "passive_slots": 3}
const DEFAULT_HERO := "knight"
const HEROES := {
	"knight": {
		"max_hp": 120, "atk": 10, "def": 2, "crit_chance": 0.05, "queue": STARTING_QUEUE,
		"innate_key": "HERO_KNIGHT_PASSIVE", "bulwark_pct": 50,
	},
	"rogue": {
		"max_hp": 105, "atk": 11, "def": 2, "crit_chance": 0.10, "queue": ["R-ST1", "R-ST2", "R-ST3", "R-ST4"],
		"innate_key": "PASSIVE_R_INNATE", "innate": "R-INNATE", "innate_pct": 20,
	},
}

const COMBAT := {
	"min_damage": 1,
	"shield_cap_ratio": 0.5,
	"poison_max_stacks": 10,
	"poison_tick": 1.0,
	"poison_damage_per_stack": 1,
	"poison_decay_interval": 3.0,
	"poison_decay_stacks": 1,
	"curse_duration": 4.0,
	"sudden_death_start": 36.0,
	"sudden_death_step": 4.0,
	"sudden_death_bonus": 0.25,
	"speed_options": [1.0, 2.0],
}

const RUN := {
	"last_floor": 10, "shop_floor": 5,
	"enemy_scale_per_floor": 0.08,
	"reward_heal_ratio": 0.30, "shop_heal_ratio": 0.20,
	"draft_choices": 3, "rare_weight": 1, "common_weight": 2, "discard_gold": 10,
	"normal_draft_level": 1, "hard_draft_level": 2, "hard_draft_min_count": 1,
}

## ความยากแบบ "ท้าทาย": ตัวคูณทับค่าตามสเปกในตารางมอน/บอส (1.0 = ตามสเปก)
const DIFFICULTY := {"enemy_hp": 0.8, "enemy_atk": 0.7, "boss_hp": 0.7, "boss_atk": 0.7}

## ครั้งที่เกินรายการใช้ราคาสุดท้าย
const REROLL_DRAFT := [10, 20, 35, 55]
const REROLL_SHOP := [8, 16, 28]

## โล่จากท่าที่ไม่ได้กำหนดเพดานของตัวเอง (ยังติดเพดาน 50% Max HP)
const NO_CAP := 9999

const BASIC_ATTACK_ID := "BASIC"
const STARTING_QUEUE := ["ST-1", "ST-2"]

const SKILLS := {
	# --- เริ่มต้น (ไม่อยู่ในดราฟต์) ---
	"BASIC": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.STARTER,
		"clash": SkillData.ClashRole.STANDARD,
		"levels": [{"atk_pct": 100}],
	},
	"ST-1": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.STARTER,
		"clash": SkillData.ClashRole.STANDARD,
		"levels": [{"atk_pct": 120}],
	},
	"ST-2": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.STARTER,
		"clash": SkillData.ClashRole.COUNTER,
		"win": {"deflect_reduction_pct": 75},
		"levels": [{"shield": 8}],
	},
	"R-ST1": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.STARTER,
		"clash": SkillData.ClashRole.FAST,
		"win": {"poison": 1},
		"levels": [{"atk_pct": 70, "poison": 1}],
	},
	"R-ST2": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.STARTER,
		"clash": SkillData.ClashRole.BREAKER,
		"win": {"def_down": 2, "def_down_seconds": 6.0},
		"levels": [{"atk_pct": 45, "hits": 2}],
	},
	"R-ST3": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.STARTER,
		"clash": SkillData.ClashRole.COUNTER,
		"win": {"deflect_reflect_pct": 50},
		"levels": [{"shield": 7}],
	},
	"R-ST4": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.STARTER,
		"clash": SkillData.ClashRole.STANDARD,
		"levels": [{"atk_pct": 110}],
	},
	# --- สายพิษ ---
	"P-A1": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.POISON,
		"clash": SkillData.ClashRole.FAST,
		"win": {"poison": 2},
		"levels": [{"atk_pct": 60, "poison": 2}, {"atk_pct": 60, "poison": 3}, {"atk_pct": 60, "poison": 4}],
	},
	"P-A2": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.POISON,
		"clash": SkillData.ClashRole.STANDARD,
		"levels": [
			{"poison_mult": 2, "poison_add": 0, "poison_if_none": 1},
			{"poison_mult": 2, "poison_add": 1, "poison_if_none": 1},
			{"poison_mult": 2, "poison_add": 2, "poison_if_none": 1},
		],
	},
	"P-A3": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.POISON,
		"clash": SkillData.ClashRole.BREAKER,
		"win": {"keep_poison_pct": 50},
		"levels": [
			{"damage_per_stack": 6, "fallback_atk_pct": 50},
			{"damage_per_stack": 8, "fallback_atk_pct": 50},
			{"damage_per_stack": 10, "fallback_atk_pct": 50},
		],
	},
	"P-P1": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.POISON,
		"trigger": SkillData.Trigger.DIRECT_HIT,
		"levels": [{"chance_pct": 25, "poison": 1}, {"chance_pct": 35, "poison": 1}, {"chance_pct": 50, "poison": 1}],
	},
	"P-P2": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.POISON,
		"trigger": SkillData.Trigger.POISON_DAMAGED,
		"levels": [
			{"shield": 1, "cooldown": 1.0, "heal": 1, "interrupt_heal": 3},
			{"shield": 2, "cooldown": 1.0, "heal": 1, "interrupt_heal": 4},
			{"shield": 3, "cooldown": 1.0, "heal": 2, "interrupt_heal": 5},
		],
	},
	"P-A4": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.POISON,
		"clash": SkillData.ClashRole.FAST, "target_mode": SkillData.TargetMode.BACK,
		"win": {"front_atk_pct": 30},
		"levels": [{"atk_pct": 50, "poison": 2}, {"atk_pct": 50, "poison": 3}, {"atk_pct": 50, "poison": 4}],
	},
	"P-A5": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.POISON,
		"clash": SkillData.ClashRole.BREAKER,
		"win": {"def_down_add": 2},
		"levels": [
			{"poison": 2, "def_down": 2, "duration": 6.0},
			{"poison": 3, "def_down": 2, "duration": 6.0},
			{"poison": 4, "def_down": 2, "duration": 6.0},
		],
	},
	"P-P3": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.POISON,
		"trigger": SkillData.Trigger.POISON_DECAY, "rarity": SkillData.Rarity.RARE,
		"levels": [{"decay_seconds": 5.0}, {"decay_seconds": 6.0}, {"decay_seconds": 7.0}],
	},
	# --- สายเกราะและสะท้อน ---
	"S-A1": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.SHIELD,
		"clash": SkillData.ClashRole.STANDARD,
		"levels": [{"shield": 12}, {"shield": 18}, {"shield": 26}],
	},
	"S-A2": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.SHIELD,
		"clash": SkillData.ClashRole.COUNTER,
		"win": {"thorns_duration_mult": 2},
		"levels": [
			{"shield": 8, "thorns": 3, "duration": 6.0},
			{"shield": 12, "thorns": 5, "duration": 6.0},
			{"shield": 16, "thorns": 7, "duration": 6.0},
		],
	},
	"S-A3": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.SHIELD,
		"clash": SkillData.ClashRole.BREAKER,
		"win": {"stun": true},
		"levels": [{"atk_pct": 160, "shield_pct": 50}, {"atk_pct": 160, "shield_pct": 75}, {"atk_pct": 160, "shield_pct": 100}],
	},
	"S-P1": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.SHIELD,
		"trigger": SkillData.Trigger.HERO_HIT_SHIELDED,
		"levels": [{"reflect": 6}, {"reflect": 9}, {"reflect": 13}],
	},
	"S-P2": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.SHIELD,
		"trigger": SkillData.Trigger.SHIELD_BROKEN,
		"levels": [{"heal": 6}, {"heal": 9}, {"heal": 12}],
	},
	"S-A4": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.SHIELD,
		"clash": SkillData.ClashRole.FAST,
		"win": {"shield": 6},
		# ล้าง 10 = ทั้งหมด (พิษสะสมได้สูงสุด 10)
		"levels": [{"shield": 6, "cleanse": 1}, {"shield": 9, "cleanse": 2}, {"shield": 12, "cleanse": 10}],
	},
	"S-A5": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.SHIELD,
		"clash": SkillData.ClashRole.COUNTER,
		"win": {"thorns": [3, 4, 5], "thorns_seconds": 6.0},
		"levels": [{"shield": 10}, {"shield": 14}, {"shield": 18}],
	},
	"S-P3": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.SHIELD,
		"trigger": SkillData.Trigger.CLASH_WON, "rarity": SkillData.Rarity.RARE,
		"levels": [{"shield": 4}, {"shield": 6}, {"shield": 8}],
	},
	# --- สายคอมโบ / ตีทะลุ ---
	"B-A1": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.BURST,
		"clash": SkillData.ClashRole.BREAKER,
		"win": {"def_down_mult": 2},
		"levels": [
			{"atk_pct": 60, "def_down": 3, "duration": 8.0},
			{"atk_pct": 60, "def_down": 5, "duration": 8.0},
			{"atk_pct": 60, "def_down": 7, "duration": 8.0},
		],
	},
	"B-A2": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.BURST,
		"clash": SkillData.ClashRole.FAST,
		"win": {"mark_uses": 2},
		"levels": [
			{"bonus_pct": 40, "duration": 8.0},
			{"bonus_pct": 60, "duration": 8.0},
			{"bonus_pct": 80, "duration": 8.0},
		],
	},
	"B-A3": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.BURST,
		"clash": SkillData.ClashRole.COUNTER,
		"win": {"deflect_reflect_debuffed_pct": 100},
		"levels": [
			{"atk_pct": 220, "condition_bonus_pct": 50, "kill_heal": 8},
			{"atk_pct": 280, "condition_bonus_pct": 50, "kill_heal": 8},
			{"atk_pct": 340, "condition_bonus_pct": 50, "kill_heal": 8},
		],
	},
	"B-A4": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.BURST,
		"clash": SkillData.ClashRole.FAST,
		"win": {"next_pct": 25},
		"levels": [{"atk_pct": 110, "shield": 6}, {"atk_pct": 135, "shield": 6}, {"atk_pct": 160, "shield": 6}],
	},
	"B-A5": {
		"type": SkillData.Type.ACTIVE, "archetype": SkillData.Archetype.BURST,
		"clash": SkillData.ClashRole.COUNTER,
		"win": {"damage_pct": 30},
		"levels": [{"atk_pct": 155}, {"atk_pct": 190}, {"atk_pct": 225}],
	},
	"B-P1": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.BURST,
		"trigger": SkillData.Trigger.HIT_MARKED_OR_BROKEN,
		"levels": [{"flat_bonus": 3, "chain_pct": 25}, {"flat_bonus": 5, "chain_pct": 40}, {"flat_bonus": 7, "chain_pct": 55}],
	},
	"B-P2": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.BURST,
		"trigger": SkillData.Trigger.UNIT_KILLED,
		"levels": [{"bonus_pct": 30, "kill_heal": 4}, {"bonus_pct": 45, "kill_heal": 6}, {"bonus_pct": 60, "kill_heal": 8}],
	},
	"B-P3": {
		"type": SkillData.Type.PASSIVE, "archetype": SkillData.Archetype.BURST,
		"trigger": SkillData.Trigger.CLASH_WON, "rarity": SkillData.Rarity.RARE,
		"levels": [{"chain_pct": 15}, {"chain_pct": 20}, {"chain_pct": 25}],
	},
}

const ENEMIES := {
	"M1": {"hp": 28, "atk": 6, "def": 0,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.GUARD, "shield": 6},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
		]},
	"M2": {"hp": 40, "atk": 10, "def": 1,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEAVY, "atk_pct": 150},
			{"intent": EnemyData.Intent.GUARD, "shield": 8},
		]},
	"M3": {"hp": 26, "atk": 8, "def": 0, "prefers_back": true,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEAVY, "atk_pct": 130},
		]},
	"M4": {"hp": 34, "atk": 6, "def": 0,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEX, "poison": 1},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEX, "poison": 1},
		]},
	"M5": {"hp": 75, "atk": 14, "def": 4, "starting_shield": 15,
		"queue": [
			{"intent": EnemyData.Intent.GUARD, "shield": 10},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEAVY, "atk_pct": 140},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
		]},
	"M6": {"hp": 32, "atk": 6, "def": 0, "prefers_back": true,
		"queue": [
			{"intent": EnemyData.Intent.HEX, "curse_pct": 25},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEX, "poison": 1},
			{"intent": EnemyData.Intent.GUARD, "shield": 6},
		]},
	"M7": {"hp": 55, "atk": 11, "def": 2,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEAVY, "atk_pct": 130, "break_shield_pct": 50},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 60, "hits": 2},
			{"intent": EnemyData.Intent.GUARD, "shield": 8},
		]},
	"M8": {"hp": 95, "atk": 15, "def": 5,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.GUARD, "shield": 12},
			{"intent": EnemyData.Intent.HEAVY, "atk_pct": 170},
			{"intent": EnemyData.Intent.HEX, "poison": 2, "curse_pct": 25},
		]},
}

const BOSSES := {
	"BOSS_A": {
		"hp": 440, "atk": 25, "def": 7, "starting_shield": 45,
		"queue": [
			{"intent": EnemyData.Intent.GUARD, "shield": 20, "shield_cap": 60},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100},
			{"intent": EnemyData.Intent.HEAVY, "atk_pct": 150},
			{"intent": EnemyData.Intent.GUARD, "shield": 20, "shield_cap": 60},
		],
		"signature": {"harden_time": 15.0, "harden_def": 3},
	},
	"BOSS_B": {
		"hp": 440, "atk": 13, "def": 2,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 70, "hits": 2},
			{"intent": EnemyData.Intent.HEX, "poison": 3},
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 70, "hits": 2},
			{"intent": EnemyData.Intent.HEAVY, "atk_pct": 180},
		],
		"signature": {
			"lifesteal": 0.4, "lifesteal_poisoned_mult": 0.5,
		},
	},
	"BOSS_C": {
		"hp": 420, "atk": 16, "def": 3,
		"queue": [
			{"intent": EnemyData.Intent.STRIKE, "atk_pct": 100, "name_key": "BOSS_C_SLOT1"},
			{"intent": EnemyData.Intent.HEX, "curse_pct": 30, "name_key": "BOSS_C_SLOT2"},
			{"intent": EnemyData.Intent.GUARD, "shield": 15, "name_key": "BOSS_C_SLOT3"},
			{"intent": EnemyData.Intent.HEX, "poison": 2, "drain": 6, "name_key": "BOSS_C_SLOT4"},
		],
		# เส้นใยแค้น: HEX สำเร็จครบ threads_need ครั้ง ATK +threads_atk สูงสุด threads_max ครั้ง
		"signature": {"threads_need": 3, "threads_atk": 3, "threads_max": 2},
	},
}

## Soul Shard ที่ได้เมื่อจบรอบ first_* ได้ครั้งเดียวตลอด (first_boss = ต่อบอสหนึ่งตัว)
const SHARDS := {"per_floor": 2, "reach_boss": 3, "boss_win": 10, "first_shop": 5, "first_boss": 5}

## ต้นไม้ถาวร รวม 200 Shard: cost = ราคาแต่ละระดับ, needs = Node ที่ต้องปลดก่อน, value = ผลต่อระดับ
const META := {
	"MT-01": {"cost": [10], "needs": "", "value": 1},
	"MT-02": {"cost": [8, 12], "needs": "", "value": 5},
	"MT-03": {"cost": [18], "needs": "MT-01", "value": 1},
	"MT-04": {"cost": [10, 14], "needs": "MT-01", "value": 8},
	"MT-05": {"cost": [22], "needs": "MT-02", "value": 20},
	"MT-06": {"cost": [35], "needs": "MT-03", "value": 1},
	"MT-07": {"cost": [30], "needs": "MT-04", "value": 1},
	"MT-08": {"cost": [15], "needs": "MT-05", "value": 1},
	"MT-09": {"cost": [12, 14], "needs": "MT-05", "value": 5},
}

## หน้าจบ Demo: แสดงเมื่อชนะครบทุกบอสหรือเล่นครบ runs รอบ / ลิงก์ว่าง = ซ่อนปุ่ม
const DEMO := {"runs": 12, "wishlist_url": "", "feedback_url": ""}

const FLOORS := {
	1: {"normal": {"enemies": ["M1"], "gold": 18}, "hard": {"enemies": ["M1", "M1"], "gold": 28}},
	2: {"normal": {"enemies": ["M2"], "gold": 20}, "hard": {"enemies": ["M2", "M3"], "gold": 32}},
	3: {"normal": {"enemies": ["M1", "M3"], "gold": 22}, "hard": {"enemies": ["M2", "M6", "M1"], "gold": 34}},
	4: {"normal": {"enemies": ["M2", "M6"], "gold": 24}, "hard": {"enemies": ["M7", "M3"], "gold": 36}},
	6: {"normal": {"enemies": ["M2", "M4"], "gold": 24}, "hard": {"enemies": ["M5", "M4"], "gold": 36}},
	7: {"normal": {"enemies": ["M6", "M4", "M1"], "gold": 26}, "hard": {"enemies": ["M7", "M3", "M3"], "gold": 40}},
	8: {"normal": {"enemies": ["M5", "M1"], "gold": 28}, "hard": {"enemies": ["M8", "M4", "M2"], "gold": 42}},
	9: {"normal": {"enemies": ["M5", "M2"], "gold": 30}, "hard": {"enemies": ["M8", "M5", "M3"], "gold": 46}},
}

const SHOP := {
	"boss_intel": {"name_key": "UI_BOSS_INTEL_FULL", "price": 30},
	"max_hp": {"name_key": "SHOP_MAX_HP", "price": 30, "max_hp": 25, "heal": 25},
	"atk": {"name_key": "SHOP_ATK", "price": 35, "atk": 3},
	"start_shield": {"name_key": "SHOP_START_SHIELD", "price": 25, "shield": 15},
	"skill_lv2": {"name_key": "SHOP_SKILL_LV2", "price": 40, "level": 2, "count": 2},
}

## ---------- v0.2 Timeline Clash ----------

## รางวัลกลาง: แค่ท่าของศัตรูถูกยกเลิก/เบาลง ที่เหลือมาจาก "win" ของสกิลที่ใช้ชนะ
const CLASH := {
	"beat": 2.0,
	"deflect_reduction_pct": 50, "deflect_reflect_pct": 25,
	"weaken_poison_stacks": 3, "weaken_pct": 20,
	"hint_last_floor": 2,
}

const SCOUT := {"slots_per_hard_door": 1}
const CAMP := {
	"after_floor": 7,
	"upgrade": {"name_key": "UI_CAMP_UPGRADE", "price": 45},
	"sabotage": {"name_key": "UI_CAMP_SABOTAGE", "price": 40, "max_per_run": 2},
	"heal": {"name_key": "UI_CAMP_HEAL", "price": 20, "ratio": 0.35},
}
const SABOTAGE := {"guard_shield_pct": 50, "heavy_to_strike_pct": 100, "hex_pct": 50, "hex_min": 1, "strike_damage_pct": 75}

static var _skills: Dictionary = {}


static func skill(id: String) -> SkillData:
	if not _skills.has(id):
		var d: Dictionary = SKILLS[id]
		var s := SkillData.new()
		s.id = id
		s.type = d.type
		s.archetype = d.archetype
		s.levels.assign(d.levels)
		s.target_mode = d.get("target_mode", SkillData.TargetMode.FRONT)
		s.trigger = d.get("trigger", SkillData.Trigger.NONE)
		s.rarity = SkillData.Rarity.STARTER if s.archetype == SkillData.Archetype.STARTER else d.get("rarity", SkillData.Rarity.COMMON)
		s.clash_role = d.get("clash", SkillData.ClashRole.STANDARD)
		s.win = d.get("win", {})
		_skills[id] = s
	return _skills[id]


## พูลดราฟต์และร้าน สกิลหายากอยู่ในพูลเมื่อปลด MT-06 แล้วเท่านั้น
static func draft_ids(with_rare: bool = false) -> Array[String]:
	var out: Array[String] = []
	for id: String in SKILLS:
		var rarity := skill(id).rarity
		if rarity == SkillData.Rarity.COMMON or (with_rare and rarity == SkillData.Rarity.RARE):
			out.append(id)
	return out


static func enemy(id: String) -> EnemyData:
	return _fill_enemy(EnemyData.new(), id, ENEMIES[id])


static func hero(id: String) -> Dictionary:
	return HEROES[id]


static func hero_key(id: String) -> String:
	return "HERO_%s_NAME" % id.to_upper()


## ค่าตามตารางสเปก ยังไม่คูณความยาก (ไฟต์จริงใช้ boss_enemies)
static func boss(id: String) -> BossData:
	var b := BossData.new()
	_fill_enemy(b, id, BOSSES[id])
	return b


static func _fill_enemy(e: EnemyData, id: String, d: Dictionary) -> EnemyData:
	e.id = id
	e.name_key = ("%s_NAME" if id.begins_with("BOSS") else "ENEMY_%s_NAME") % id
	e.hp = d.hp
	e.atk = d.atk
	e.def = d.def
	e.signature = d.get("signature", {})
	e.queue.assign(d.queue)
	e.starting_shield = d.get("starting_shield", 0)
	e.prefers_back = d.get("prefers_back", false)
	return e


static func scale_stat(base: int, floor_no: int) -> int:
	return floori(base * (1.0 + float(RUN.enemy_scale_per_floor) * (floor_no - 1)))


static func _apply_difficulty(e: EnemyData, hp_mult: float, atk_mult: float) -> void:
	e.hp = maxi(1, roundi(e.hp * hp_mult))
	e.atk = maxi(1, roundi(e.atk * atk_mult))


## บอสสำหรับไฟต์จริง คูณความยากแล้ว
static func boss_enemies(id: String) -> Array[EnemyData]:
	var b := boss(id)
	_apply_difficulty(b, DIFFICULTY.boss_hp, DIFFICULTY.boss_atk)
	return [b]


## มอนของชั้น/ประตู สเกลตามชั้นและความยากแล้ว เรียงหน้าไปหลัง (ตัวที่ prefers_back ไปท้ายแถว)
static func floor_enemies(floor_no: int, door: String) -> Array[EnemyData]:
	var front: Array[EnemyData] = []
	var back: Array[EnemyData] = []
	for id: String in FLOORS[floor_no][door].enemies:
		var e := enemy(id)
		e.hp = scale_stat(e.hp, floor_no)
		e.atk = scale_stat(e.atk, floor_no)
		_apply_difficulty(e, DIFFICULTY.enemy_hp, DIFFICULTY.enemy_atk)
		if e.prefers_back:
			back.append(e)
		else:
			front.append(e)
	front.append_array(back)
	return front


## rerolls_done = จำนวนครั้งที่ reroll ไปแล้วในหน้านี้
static func reroll_price(prices: Array, rerolls_done: int) -> int:
	return prices[mini(rerolls_done, prices.size() - 1)]
