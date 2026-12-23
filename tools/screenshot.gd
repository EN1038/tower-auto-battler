extends SceneTree
## ใช้: godot --path . --script res://tools/screenshot.gd -- <ไฟล์ปลายทาง.png> [ข้ามไปวินาทีที่ของไฟต์] [--floor=... ฯลฯ] [--hold=0.3]
## --hold = วินาทีที่รอหลังข้ามเวลา (ปกติ 1.0, ใช้ 0.3 เพื่อจับข้อความ Clash)
## ข้ามเวลาไฟต์ทันที ไม่ต้องรอเวลาจริง


func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(
			func(a: String) -> bool: return not a.begins_with("--"))
	if args.is_empty():
		push_error("ต้องระบุไฟล์ปลายทาง")
		quit(1)
		return
	var hold := 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hold="):
			hold = float(a.get_slice("=", 1))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	if args.size() > 1:
		var screens := main.get_children().filter(func(n: Node) -> bool: return n is CombatScreen)
		if screens.is_empty():
			push_error("ข้ามเวลาได้เฉพาะตอนเริ่มไฟต์ด้วย --floor=...")
			quit(1)
			return
		screens[0].engine.advance(maxf(0.0, float(args[1]) - screens[0].engine.time))
		# ปกติรอให้ตัวเลขดาเมจที่ค้างจากการข้ามเวลาหายไป
		await create_timer(hold).timeout
	await RenderingServer.frame_post_draw
	quit(0 if root.get_texture().get_image().save_png(args[0]) == OK else 1)
