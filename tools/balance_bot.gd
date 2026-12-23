extends SceneTree
## บอตวัดความยาก: เลือกรางวัลจาก "รอดไฟต์ถัดไปไหม" + "บิลด์นี้สู้บอสทุกตัวได้แค่ไหนเมื่อเลือดเต็ม"
## จัดคิวโดยลองในหัว (จำลอง) เฉพาะสิ่งที่ผู้เล่นเห็น: คิวของศัตรูทุกตัว และช่องบอสที่เปิดแล้ว (frontonly = 1 ดูแค่ตัวหน้าสุดแบบบอต v0.3.0)
## ช่องที่ปิดคิดเป็นโจมตีแรงเฉลี่ย ไม่รู้ตัวบอสจนกว่าจะซื้อข้อมูล (ลองกับทุกตัว) / Reroll เฉพาะครั้งที่ฟรี (MT-01)
## ใช้: godot --headless --path . --script res://tools/balance_bot.gd -- [--seed=1000] [--runs=40] [--limit=40]
##      [--random=1] [--hard=0.0] [--ehp=1.0] [--eatk=1.0] [--bhp=1.0] [--batk=1.0]
## hard = โอกาสเลือกประตูยาก, e* = ตัวคูณมอน, b* = ตัวคูณบอส (คูณทับ GameData.DIFFICULTY อีกชั้น), random = เล่นสุ่มล้วน (เร็ว ใช้หารอบค้าง), limit = วินาทีสูงสุด (รันหลายชุดพร้อมกันด้วย seed ต่างกันได้)
## arch = หยิบเฉพาะสกิลสายเดียว 1 พิษ 2 เกราะ 3 คอมโบ (0 = ทุกสาย, ติดลบ = ทุกสายยกเว้นสายนั้น), nopoison = 1 ตัดพิษของนักเวทพิษออก (ใช้ทดสอบสมมติฐาน)
## m5atk = ตัวคูณ ATK อัศวินเกราะหนัก
## clash = 0 จัดคิวโดยไม่ดูคิวศัตรูเลย (ไว้เทียบว่า Clash มีผลไหม), camp = 0 ไม่ซื้อของในแคมป์, intel = 1 ซื้อข้อมูลบอสที่ร้านก่อนอย่างอื่น
## hero = knight|rogue, boss = BOSS_A|BOSS_B|BOSS_C (บังคับบอส), meta = 0|max|MT-01,MT-02 (ปลดทุก Node หรือเฉพาะที่ระบุ), rare = 1 เปิดพูล Rare อย่างเดียว
## coloronly = 1 ดูแต่สีล้วน (เท่ากับ color = 2)
## career = 16 เล่นต่อเนื่องแบบมี Shard จริง ซื้อ Node ถูกสุดหลังทุกรอบ (runs = จำนวนผู้เล่นจำลอง) พิมพ์บรรทัด CAREER แทน
## color = 1 จัดคิวด้วยการจับคู่สีอย่างเดียว (นับช่องที่แก้ทางได้ ไม่สนผลสกิล) / 2 = หยิบรางวัลแบบไม่อ่านสกิลด้วย

const S := RunManager.State
## HP เหลือหลังไฟต์ถัดไปที่ถือว่าปลอดภัยพอ เกินกว่านี้ไม่นับค่า
const SAFE_HP := 60.0
## จำนวนลำดับคิวที่ลองต่อการ์ดหนึ่งใบ (ก่อนไฟต์จริงลองครบทุกลำดับ)
const QUICK_ORDERS := 6
const ARCH_PREFIX := ["", "P-", "S-", "B-"]

var _opt := {"seed": 1000.0, "runs": 40.0, "limit": 40.0, "random": 0.0, "hard": 0.0, "ehp": 1.0, "eatk": 1.0, "bhp": 1.0, "batk": 1.0, "arch": 0.0, "nopoison": 0.0, "m5atk": 1.0, "clash": 1.0, "camp": 1.0, "intel": 0.0, "color": 0.0, "coloronly": 0.0, "rare": 0.0, "career": 0.0, "frontonly": 0.0}
var _hero := GameData.DEFAULT_HERO
var _boss := ""
var _meta := {}
var _boss_results := {}
var _floor_times: Array[float] = []
var _boss_times: Array[float] = []
var _sudden := 0
var _shop_gold := 0
var _shops := 0
var _stuck := 0
var _camps := 0
var _camp_gold := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var key := a.get_slice("=", 0).trim_prefix("--")
		var value := a.get_slice("=", 1)
		match key:
			"hero":
				_hero = value
			"boss":
				_boss = value
			"meta":
				for id: String in (GameData.META.keys() if value == "max" else Array(value.split(",", false))):
					if GameData.META.has(id):
						_meta[id] = GameData.META[id].cost.size()
			_:
				_opt[key] = float(value)
	if _opt.coloronly > 0.0:
		_opt.color = 2.0
	if _opt.career > 0.0:
		_careers()
		quit()
		return
	var died := {}
	var done := 0
	var clashes := {"shatter": 0, "deflect": 0, "interrupt": 0}
	var shards := 0
	var bought := [0, 0, 0]
	var revealed := 0
	for i in int(_opt.runs):
		if Time.get_ticks_msec() > _opt.limit * 1000.0:
			break
		var m := _new_run(int(_opt.seed) + i, _meta)
		_play(m, GameRng.new(i))
		done += 1
		for part: int in MetaProgress.run_shards(m).values():
			shards += part
		for kind: String in clashes:
			clashes[kind] += m.run.clash_wins[kind]
		bought[0] += m.run.camp_upgrades
		bought[1] += m.run.sabotage_count()
		bought[2] += m.run.camp_heals
		if m.run.floor == int(GameData.RUN.last_floor):
			revealed += m.run.boss_slots_revealed.count(true)
		if not m.won:
			died[m.run.floor] = died.get(m.run.floor, 0) + 1
	died.sort()
	_floor_times.sort()
	_boss_times.sort()
	var died_total := 0
	for n: int in died.values():
		died_total += n
	print("RESULT runs=%d won=%d died=%s boss[win,total]=%s floor_median=%.1f floor_mean=%.1f boss_median=%.1f stuck=%d sudden=%d/%d shop_gold=%.0f clash_per_run=%.1f %s camps=%d camp_gold=%.0f camp[up,sab,heal]=%s slots_open_at_boss=%.1f shards=%d" % [
		done, done - died_total, died, _boss_results, _median(_floor_times), _mean(_floor_times), _median(_boss_times), _stuck, _sudden,
		_floor_times.size() + _boss_times.size(), float(_shop_gold) / maxi(1, _shops),
		float(clashes.shatter + clashes.deflect + clashes.interrupt) / maxi(1, done), clashes, _camps, float(_camp_gold) / maxi(1, _camps),
		bought, float(revealed) / maxi(1, _boss_times.size()), shards])
	quit()


func _new_run(seed_value: int, nodes: Dictionary) -> RunManager:
	var m := RunManager.new()
	m.start_run(seed_value, _hero, nodes)
	if _boss != "":
		m.run.rolled_boss_id = _boss
	if _opt.rare > 0.0:
		m.run.rare_pool_unlocked = true
	return m


## เล่นหนึ่งรอบจนจบ
func _play(m: RunManager, bot: GameRng) -> void:
	while m.state != S.RUN_RESULT:
		match m.state:
			S.DOOR_SELECT, S.BOSS_PREP:
				var is_boss := m.state == S.BOSS_PREP
				var door := "hard" if bot.chance(_opt.hard) else "normal"
				if _opt.random > 0.0:
					m.swap_queue(bot.range_int(0, 3), bot.range_int(0, 3))
				else:
					if _opt.color > 0.0:
						_color_order(m.run, door)
					else:
						_best_order(m, m.run, m.run.floor, door, 3)
				if is_boss:
					m.start_boss()
				else:
					m.choose_door(door)
				var e := CombatEngine.new()
				e.setup(m.run, _scaled(m.current_enemies()), m.rng, m.hero_start_shield())
				var r := e.run_to_end(600.0)
				if not r.ended:
					_stuck += 1
				(_boss_times if is_boss else _floor_times).append(r.time)
				_sudden += int(r.sudden_death)
				if is_boss:
					var key: String = m.run.rolled_boss_id
					var pair: Array = _boss_results.get(key, [0, 0])
					_boss_results[key] = [pair[0] + int(r.won), pair[1] + 1]
				m.finish_fight(r.won, r.hero_hp, e.clash_wins)
			S.REWARD:
				if _opt.random > 0.0:
					_random_reward(m, bot)
				elif _opt.color > 1.0:
					_color_reward(m, bot)
				else:
					_choose_reward(m)
			S.SHOP:
				_shops += 1
				_shop_gold += m.run.gold
				if _opt.intel > 0.0:
					m.buy_item("boss_intel")
				for item in ["atk", "max_hp"]:
					m.buy_item(item)
				for k in m.shop_offers.size():
					if not _allowed(m.shop_offers[k].id):
						continue
					if m.buy_skill(k) == "needs_choice":
						m.buy_skill(k, _shop_slot(m.run))
				m.buy_item("start_shield")
				m.leave_shop()
			S.CAMP:
				_camps += 1
				_camp_gold += m.run.gold
				if _opt.random > 0.0:
					_random_camp(m, bot)
				elif _opt.camp > 0.0:
					_use_camp(m)
				_camp_gold -= m.run.gold
				m.leave_camp()


## ผู้เล่นจำลองที่เล่นต่อเนื่อง: รับ Shard แล้วซื้อ Node ที่ถูกที่สุดที่ปลดได้
func _careers() -> void:
	var length := int(_opt.career)
	for i in int(_opt.runs):
		var meta := MetaProgress.new()
		var ratios := []
		var gains := []
		for n in length:
			var m := _new_run(int(_opt.seed) + i * 100 + n, meta.nodes)
			_play(m, GameRng.new(i * 100 + n))
			gains.append(meta.finish_run(m).total)
			while true:
				var ids := GameData.META.keys().filter(func(id: String) -> bool: return meta.can_buy(id))
				if ids.is_empty():
					break
				ids.sort_custom(func(a: String, b: String) -> bool: return meta.next_cost(a) < meta.next_cost(b))
				meta.buy(ids[0])
			ratios.append(roundi(meta.tree_ratio() * 100.0))
		print("CAREER seed=%d hero=%s wins=%d total=%d tree=%s gains=%s" % [int(_opt.seed) + i * 100, _hero, meta.total_wins(), meta.shards_total, ratios, gains])


func _allowed(id: String) -> bool:
	if _opt.arch < 0.0:
		return not id.begins_with(ARCH_PREFIX[int(-_opt.arch)])
	return id.begins_with(ARCH_PREFIX[int(_opt.arch)])


## ล็อกสาย: ทับสกิลเริ่มต้นก่อน ไม่ทับสกิลในสาย
func _shop_slot(run: RunState) -> int:
	if _opt.arch > 0.0:
		for i in run.queue.size():
			if not run.queue[i].is_empty() and GameData.skill(run.queue[i].id).rarity == SkillData.Rarity.STARTER:
				return i
	return 0


func _median(v: Array[float]) -> float:
	@warning_ignore("integer_division")
	return 0.0 if v.is_empty() else v[v.size() / 2]


func _mean(v: Array[float]) -> float:
	var total := 0.0
	for x in v:
		total += x
	return total / maxi(1, v.size())


## เลือกสุ่ม: ฟื้นฟู / Reroll แล้วหยิบ / หยิบการ์ดสุ่ม / ทิ้ง
func _random_reward(m: RunManager, bot: GameRng) -> void:
	if bot.chance(0.3):
		m.choose_heal()
		return
	if bot.chance(0.3):
		m.reroll_draft()
	var i := bot.range_int(0, m.draft_offers.size() - 1)
	if m.take_offer(i) == "needs_choice":
		if bot.chance(0.2):
			m.discard_offer(i)
		elif m.take_offer(i, bot.range_int(0, 2)) == "":
			m.choose_heal()


func _scaled(list: Array[EnemyData]) -> Array[EnemyData]:
	for e in list:
		if e.id == "M5":
			e.atk = maxi(1, roundi(e.atk * _opt.m5atk))
		var is_boss := e is BossData
		if _opt.nopoison > 0.0 and not is_boss:
			e.queue.assign(e.queue.map(func(move: Dictionary) -> Dictionary: return {} if move.has("poison") else move))
		e.hp = maxi(1, roundi(e.hp * _opt["bhp" if is_boss else "ehp"]))
		e.atk = maxi(1, roundi(e.atk * _opt["batk" if is_boss else "eatk"]))
	return list


## กลุ่มศัตรูที่บอตคิดว่าจะเจอ (บอสที่ยังไม่รู้ตัว = 2 กลุ่ม)
func _foes(run: RunState, floor_no: int, door: String) -> Array:
	if floor_no != int(GameData.RUN.last_floor):
		var list := _scaled(GameData.floor_enemies(floor_no, door))
		for i in list.size():
			var seen: bool = (i == 0 or _opt.frontonly == 0.0) and _opt.clash > 0.0
			_hide(list[i], [seen, seen, seen, seen])
		return [list]
	var out := []
	for id: String in ([run.rolled_boss_id] if run.boss_intel_bought else GameData.BOSSES.keys()):
		var boss := _scaled(BossScout.apply_sabotage(run, GameData.boss_enemies(id)))
		_hide(boss[0], run.boss_slots_revealed.map(func(open: bool) -> bool: return open and _opt.clash > 0.0))
		if _opt.clash > 0.0 and not run.boss_intel_bought:
			# ช่องที่เปิดแล้วเห็นท่าจริงของบอสรอบนี้ แม้กำลังลองกับอีกตัว
			var real := BossScout.queue(run)
			for i in real.size():
				if run.boss_slots_revealed[i]:
					boss[0].queue[i] = real[i]
		out.append(boss)
	return out


## ช่องที่มองไม่เห็นกลายเป็นโจมตีแรงเฉลี่ยของตัวนั้น
func _hide(e: EnemyData, seen: Array) -> void:
	var total := 0.0
	for move in e.queue:
		total += float(move.get("atk_pct", 0)) * int(move.get("hits", 1))
	for i in e.queue.size():
		if not seen[i]:
			e.queue[i] = {"intent": EnemyData.Intent.STRIKE, "atk_pct": total / e.queue.size()}


func _score(m: RunManager, run: RunState, floor_no: int, door: String, tries: int) -> float:
	var total := 0.0
	for s in tries:
		for foes: Array[EnemyData] in _foes(run, floor_no, door):
			var e := CombatEngine.new()
			e.setup(run, foes, GameRng.new(s), m.hero_start_shield())
			var r := e.run_to_end(200.0)
			if r.won:
				total += r.hero_hp
			else:
				for u in e.enemies:
					total -= 100.0 * u.hp / u.max_hp
	return total


## จัดคิวของ run เป็นลำดับที่ดีที่สุด คืนคะแนน
func _best_order(m: RunManager, run: RunState, floor_no: int, door: String, tries: int = 1, max_orders: int = 24) -> float:
	var base := run.queue.duplicate(true)
	var best_queue := base
	var best := -INF
	var seen := {}
	for a in 4:
		for b in 4:
			for c in 4:
				if a == b or b == c or a == c or seen.size() >= max_orders:
					continue
				# เริ่มจากลำดับปัจจุบัน แล้วค่อยสลับให้หลากหลาย
				var order := [a, (a + b) % 4, (a + c) % 4] if max_orders < 24 else [a, b, c]
				if order[0] == order[1] or order[1] == order[2] or order[0] == order[2]:
					continue
				var q: Array[Dictionary] = [base[order[0]], base[order[1]], base[order[2]], base[6 - order[0] - order[1] - order[2]]]
				if seen.has(str(q)):
					continue
				seen[str(q)] = true
				run.queue = q
				var v := _score(m, run, floor_no, door, tries)
				if v > best:
					best = v
					best_queue = q
	run.queue = best_queue
	return best


## ลำดับแรกที่แก้ทางได้มากช่องที่สุด นับเฉพาะช่องที่ผู้เล่นเห็น
func _color_order(run: RunState, door: String) -> void:
	var foes := []
	if run.floor == int(GameData.RUN.last_floor):
		var foe := BossScout.queue(run).duplicate()
		for i in foe.size():
			if not run.boss_slots_revealed[i]:
				foe[i] = {}
		foes.append(foe)
	else:
		for e in GameData.floor_enemies(run.floor, door):
			foes.append(e.queue)
		if _opt.frontonly > 0.0:
			foes.resize(1)
	var base := run.queue.duplicate(true)
	var best := -1
	for a in 4:
		for b in 4:
			for c in 4:
				if a == b or b == c or a == c:
					continue
				var q: Array[Dictionary] = [base[a], base[b], base[c], base[6 - a - b - c]]
				var n := 0
				for i in 4:
					n += int(not ClashSystem.matching(q[i], foes.map(func(f: Array) -> Dictionary: return f[i])).is_empty())
				if n > best:
					best = n
					run.queue = q


## เลือกการ์ดจากสีอย่างเดียว: อัปใบที่มี > สีที่ยังไม่มี > มีสี > อื่น ๆ (เท่ากันสุ่ม) ใส่แทนช่องสีเทาก่อน / เลือดต่ำกว่าครึ่งฟื้นฟู
func _color_reward(m: RunManager, bot: GameRng) -> void:
	if m.run.hero_hp < m.run.hero_max_hp * 0.5:
		m.choose_heal()
		return
	var held := m.run.queue.map(func(d: Dictionary) -> int: return GameData.skill(d.get("id", GameData.BASIC_ATTACK_ID)).clash_role)
	var i := 0
	var best := -1.0
	for k in m.draft_offers.size():
		var role := GameData.skill(m.draft_offers[k].id).clash_role
		var v := bot.range_int(0, 99) / 100.0
		if DraftSystem.owned_level(m.run, m.draft_offers[k].id) > 0:
			v += 3.0
		elif role != SkillData.ClashRole.STANDARD:
			v += 1.0 if role in held else 2.0
		if v > best:
			best = v
			i = k
	if best < 1.0 and m.reroll_price() == 0 and m.reroll_draft():
		_color_reward(m, bot)
		return
	if m.take_offer(i) != "needs_choice":
		return
	var slot := bot.range_int(0, 2)
	if GameData.skill(m.draft_offers[i].id).type == SkillData.Type.ACTIVE:
		for k in m.run.queue.size():
			if GameData.skill(m.run.queue[k].id).clash_role == SkillData.ClashRole.STANDARD:
				slot = k
	m.take_offer(i, slot)


func _choose_reward(m: RunManager) -> void:
	var next: int = m.run.floor + 1
	if next == int(GameData.RUN.shop_floor):
		next += 1
	var healed: RunState = m.run.duplicate(true)
	healed.hero_hp += m.heal_amount()
	var best := _value(m, healed, next)
	var pick := -1
	var pick_slot := -1
	for i in m.draft_offers.size():
		if not _allowed(m.draft_offers[i].id):
			continue
		for slot in range(-1, 4):
			var copy: RunState = m.run.duplicate(true)
			var result := DraftSystem.take(copy, m.draft_offers[i], slot)
			if result == "needs_choice" or result == "":
				continue
			var v := _value(m, copy, next)
			if v > best:
				best = v
				pick = i
				pick_slot = slot
			if result != "replaced":
				break
	if pick < 0 and m.reroll_price() == 0 and m.reroll_draft():
		_choose_reward(m)
	elif pick < 0:
		m.choose_heal()
	else:
		m.take_offer(pick, pick_slot)


func _value(m: RunManager, run: RunState, next: int) -> float:
	var survive := _best_order(m, run, next, "normal", 1, QUICK_ORDERS)
	if survive <= 0.0:
		return survive - 1000.0
	var full: RunState = run.duplicate(true)
	full.hero_hp = full.hero_max_hp
	var strength := 0.0
	var foes := _foes(full, int(GameData.RUN.last_floor), "")
	for boss: Array[EnemyData] in foes:
		var e := CombatEngine.new()
		e.setup(full, boss, GameRng.new(0), m.hero_start_shield())
		var result := e.run_to_end(200.0)
		strength += 100.0 + result.hero_hp if result.won else 100.0 * (1.0 - float(e.enemies[0].hp) / e.enemies[0].max_hp)
	return minf(survive, SAFE_HP) + strength / foes.size()


## แคมป์: เลือดน้อยฟื้นก่อน → อัปสกิลที่ทำให้บิลด์ดีขึ้นที่สุด → ตัดกำลังช่องบอสที่แรง → เศษทองฟื้นเลือด
func _use_camp(m: RunManager) -> void:
	while m.run.hero_hp < m.run.hero_max_hp * 0.6 and m.camp_heal():
		pass
	while true:
		var best := _value(m, m.run.duplicate(true), m.run.floor)
		var pick := ""
		for entry: Dictionary in m.run.queue + m.run.passives:
			if entry.is_empty() or not CampSystem.can_upgrade(m.run, entry.id):
				continue
			var copy: RunState = m.run.duplicate(true)
			CampSystem.upgrade(copy, entry.id)
			var v := _value(m, copy, m.run.floor)
			if v > best:
				best = v
				pick = entry.id
		if pick == "" or not m.camp_upgrade(pick):
			break
	for intent in [EnemyData.Intent.HEAVY, EnemyData.Intent.HEX, EnemyData.Intent.GUARD, EnemyData.Intent.STRIKE]:
		var queue := BossScout.queue(m.run)
		for slot in queue.size():
			if queue[slot].intent == intent and not queue[slot].has("sabotaged"):
				m.camp_sabotage(slot)
	while m.run.hero_hp < m.run.hero_max_hp * 0.9 and m.camp_heal():
		pass


func _random_camp(m: RunManager, bot: GameRng) -> void:
	for i in bot.range_int(0, 4):
		match bot.range_int(0, 2):
			0:
				var held := (m.run.queue + m.run.passives).filter(func(d: Dictionary) -> bool: return not d.is_empty())
				m.camp_upgrade(held[bot.range_int(0, held.size() - 1)].id)
			1:
				m.camp_sabotage(bot.range_int(0, 3))
			2:
				m.camp_heal()
