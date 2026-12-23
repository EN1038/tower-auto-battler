class_name PlayClock
extends RefCounted
## เวลาเล่นจริงของรอบ: ไม่นับตอนอยู่หน้าต่างอื่น หรือไม่แตะเมาส์/ปุ่มเกินกำหนดนอกไฟต์

## กันเครื่องหลับแล้วตื่นมาได้เฟรมเดียวยาวหลายนาที
const MAX_FRAME := 1.0

var seconds: float = 0.0
var _idle: float = 0.0


func reset() -> void:
	seconds = 0.0
	_idle = 0.0


## ผู้เล่นขยับเมาส์หรือกดปุ่ม
func touch() -> void:
	_idle = 0.0


func tick(delta: float, focused: bool, fighting: bool) -> void:
	if not focused:
		return
	delta = minf(delta, MAX_FRAME)
	_idle = 0.0 if fighting else _idle + delta
	if _idle <= GameData.IDLE_LIMIT:
		seconds += delta
