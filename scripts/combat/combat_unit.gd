class_name CombatUnit
extends RefCounted
## สถานะของยูนิตหนึ่งตัวในไฟต์ (เวลาทุกอย่างนับเป็น tick จำนวนเต็ม)

var id: String
var name_key: String
var is_hero: bool = false
var max_hp: int
var hp: int
var atk: int
var def: int
var shield: int = 0
var poison: int = 0
var thorns: int = 0
var armor_break: int = 0
var mark_pct: int = 0
## โจมตีตรงได้อีกกี่ครั้งก่อนเครื่องหมายหาย
var mark_uses: int = 0
## คำสาป: ผลของช่องคิวถัดไปลดลง (%)
var curse_pct: int = 0

# เวลาที่เหลือของสถานะ
var thorns_ticks: int = 0
var armor_break_ticks: int = 0
var mark_ticks: int = 0
var curse_ticks: int = 0
var poison_tick_in: int = 0
var poison_decay_in: int = 0

## คิวท่าของศัตรู (ว่าง = ไม่ลงมือ)
var queue: Array[Dictionary] = []
## มึนงง: ข้ามท่าในจังหวะถัดไป
var stunned: bool = false
var signature: Dictionary = {}
# ท่าตามเวลา (tick ที่เหลือ 0 = ไม่มี)
var harden_in: int = 0
var hardened: bool = false
## เส้นใยแค้น (บอส C): สายใยที่สะสม / จำนวนครั้งที่ ATK เพิ่มแล้ว
var threads: int = 0
var grudges: int = 0
## เคยโดนในไฟต์นี้หรือไม่
var was_poisoned: bool = false
var was_armor_broken: bool = false
## โล่ก่อนโดนโจมตีตรงครั้งล่าสุด
var shield_before_hit: int = 0


func display_name() -> String:
	return Loc.t(name_key)


func is_alive() -> bool:
	return hp > 0


func move(slot: int) -> Dictionary:
	return queue[slot] if slot < queue.size() else {}


## พิษถึงเกณฑ์ ดาเมจโจมตีลดลง (มีผลกับศัตรูเท่านั้น)
func is_weakened() -> bool:
	return not is_hero and poison >= int(GameData.CLASH.weaken_poison_stacks)
