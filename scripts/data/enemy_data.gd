class_name EnemyData
extends Resource

## เจตนาของช่องคิวศัตรู (v0.2)
enum Intent { GUARD, HEAVY, STRIKE, HEX }

@export var id: String
@export var name_key: String
@export var hp: int
@export var atk: int
@export var def: int
## ความสามารถติดตัวที่ไม่ใช่ท่าในคิว เช่น {"lifesteal": 0.4}
@export var signature: Dictionary = {}
## คิว 4 ช่อง (v0.2) ช่องละ {"intent", ค่าของท่า}
@export var queue: Array[Dictionary] = []
@export var starting_shield: int = 0
## true = ยืนหลังเมื่อมีมอนชนิดอื่น
@export var prefers_back: bool = false


func display_name() -> String:
	return Loc.t(name_key)


func signature_text() -> String:
	return Loc.t(name_key.replace("_NAME", "_SIG"))
