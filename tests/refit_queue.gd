## Verify expenses and time independently of the inspector and keyboard.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Build := preload("res://sim/construction.gd")
const Hull := preload("res://sim/maintenance.gd")
const Weapons := preload("res://sim/weapons.gd")
var checks := 0
var failures := 0


func expect(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL " + why)


func ticks(g, count: int):
	for j in count:
		g.step()


func reloaded(g):
	return Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))


func setup(kind: String):
	var g = Battle.new(712)
	var i := D.cell(-2, 0)
	var b = Hull.building(i, kind)
	g.buildings[i] = b
	g.update_world()
	g.next_in = 90
	g.stock.metal = 600
	return g


func tower():
	var g = setup("gun")
	var i := D.cell(-2, 0)
	var b = g.buildings[i]
	# Fund all nine jobs and keep the emergency salvage threshold in reserve.
	g.stock.metal = D.data.upgrades.gun.reduce(func(a, fee): return a + fee, D.types.mine.cost)
	var original = g.stock.metal
	var balance = original
	for level in range(1, 10):
		var fee = D.cost({"type": "gun", "level": level})
		expect(g.upgrade(i) == "", "accept one order for level " + str(level + 1))
		balance -= fee
		expect(g.stock.metal == balance, "prepay exactly the price of that level")
		expect(b.level == 1 and b.upgrade.remaining == 2, "queue never skips the first timer")
	expect(g.upgrade(i) != "" and g.stock.metal == balance, "cannot order past the cap")
	expect(b.spent == D.types.gun.cost + original - balance, "all paid fees accounted for")
	if failures:
		return
	ticks(g, 59)
	expect(b.level == 1 and b.upgrade.remaining > 0, "first job still busy")
	g = reloaded(g)
	b = g.buildings[i]
	ticks(g, 1)
	expect(b.level == 2 and is_equal_approx(b.upgrade.remaining, 3.2), "second timer starts immediately")
	ticks(g, 96)
	expect(b.level == 3 and b.get("upgrade") and D.choices(b).size() == 2, "first tier keeps building")
	if not b.get("upgrade"):
		return
	var old = g.save()
	var old_job = old.buildings[0]
	old_job.upgradeQueue.push_front(old_job.upgrade.cost)
	old_job.erase("upgrade")
	var migrated = Battle.restore(old)
	expect(
		migrated and migrated.guns[0].get("upgrade") == b.upgrade and migrated.stock.metal == balance,
		"old paused refit resumes once, for free"
	)
	ticks(g, 17)
	var left = b.upgrade.remaining
	expect(g.choose(i, "surge") != "" and b.upgrade.remaining == left, "invalid choice cannot reset work")
	g = reloaded(g)
	b = g.buildings[i]
	expect(
		b.upgrade.remaining == left and D.choices(b).has("burst"),
		"active timer survives JSON with pending choice"
	)
	ticks(g, 127 + 192 + 252)
	expect(
		b.level == 6 and b.get("upgrade") and D.choices(b).has("burst"),
		"second tier does not overwrite first"
	)
	ticks(g, 318 + 372 + 432 + 495)
	expect(b.level == 10 and not b.get("upgrade") and not b.get("upgradeQueue"), "queue ends cleanly")
	expect(g.wave == 0 and g.core_level == 1, "no tower tier requires a wave or core level")
	expect(g.choose(i, "rotor") != "" and g.choose(i, "burst") == "", "choose first overdue tier")
	expect(g.choose(i, "rotor") == "", "choose second overdue tier")
	expect(g.choose(i, "execute") == "" and g.upgrade(i) != "", "last specialization and cap")
	expect(g.stock.metal == balance, "no double billing on promotion")
	expect(b.hp == 1000 and b.maxHp == 1000, "hull grows once per level")


func factories():
	var g = setup("ammo")
	var i := D.cell(-2, 0)
	var b = g.buildings[i]
	b.off = true
	b.progress = .375
	expect(g.upgrade(i) == "" and g.upgrade(i) == "", "production can also enqueue")
	expect(g.upgrade(i) != "", "current core limit applies to paid queue")
	ticks(g, 90)
	expect(b.level == 2 and b.get("upgrade", {}).get("duration") == 6, "sequential production duration")
	Hull.shock(g, -2, 0, .1, b.hp - 1)
	ticks(g, 180)
	expect(
		b.level == 3 and b.hp == 101 and not b.get("upgrade") and b.off and b.progress == .375,
		"nonlethal damage preserves work, missing HP and off state"
	)
	var lost = setup("ammo")
	lost.upgrade(i)
	lost.upgrade(i)
	var paid = lost.stock.metal
	Hull.shock(lost, -2, 0, .1, 100)
	ticks(lost, 300)
	expect(not lost.buildings.has(i) and lost.stock.metal == paid, "no completion or refund after loss")
	var g2 = setup("wall")
	expect(g2.upgrade(i) != "", "no tactical building jobs")


func money():
	var i := D.cell(-2, 0)
	var g = setup("gun")
	var first := D.cost(g.guns[0])
	g.stock.metal = first
	expect(g.upgrade(i) == "" and g.stock.metal == 0, "enough only for first level")
	var started = g.save()
	expect(g.upgrade(i) != "" and started == g.save(), "reject unaffordable request without mutation")
	g.stock.metal = 110
	expect(g.upgrade(i) == "" and g.upgrade(i) == "", "fund further orders")
	var paid = g.stock.metal
	var active_refund = ceili((D.types.gun.cost + first) * D.rules.refund)
	expect(Build.refund(g, g.guns[0]) == active_refund + 110 - paid, "unstarted tasks fully refundable")
	expect(g.sell(i) == "" and g.stock.metal == 110 + active_refund, "sell releases reserved funds")
	ticks(g, 320)
	expect(not g.buildings.has(i), "no callbacks for dismantled towers")


func lifecycle():
	var g = setup("mortar")
	var i = g.guns[0].i
	g.upgrade(i)
	g.upgrade(i)
	g.upgrade(i)
	ticks(g, 34)
	g.next_in = 0
	g.start_wave()
	var retry = Battle.restore(g.checkpoint)
	expect(retry and retry.guns[0].upgrade == g.guns[0].upgrade, "checkpoint tracks current work")
	ticks(retry, 122)
	expect(
		retry.guns[0].level == 3 and retry.choose(i, "fuse") == "" and retry.guns[0].get("upgrade") != null,
		"checkpoint keeps pending jobs"
	)
	var bad = g.save()
	for value in ["", [-2], [0], [1.5], [15, 15, 15, 15, 15, 15, 15, 15, 15, 15]]:
		bad.buildings[0].upgradeQueue = value
		expect(Battle.restore(bad) == null, "reject invalid queue " + str(value))
	var pilot = setup("mortar")
	var b = pilot.guns[0]
	b.level = 2
	b.xp = D.curve(2).xp - 1
	pilot.stock.metal = 200
	pilot.upgrade(b.i)
	pilot.upgrade(b.i)
	Weapons.credit_kill(pilot, b)
	expect(b.level == 3 and b.get("upgrade") and D.choices(b), "in-flight kill keeps choices and queued work")
	expect(pilot.stock.metal == 200 - D.cost(b), "refund job reached by experience")
	expect(
		pilot.choose(i, "fuse") == "" and b.get("upgrade") != null, "resume paid work after free promotion"
	)
	var academy = Battle.new(712, "academy")
	i = D.posts.academy.gun
	academy.buildings[i] = Hull.building(i, "gun")
	academy.lesson = "upgrade"
	academy.stock.metal = 300
	expect(academy.upgrade(i) == "" and academy.upgrade(i) != "", "lesson cannot be skipped by queueing")


## Version 14 used a percentage of build cost for factory orders. Its active
## job had no cost field, but each waiting entry already held its exact fee.
func prepaid_industry():
	var g = setup("ammo")
	var i := D.cell(-2, 0)
	expect(g.upgrade(i) == "" and g.upgrade(i) == "", "buy current industrial refits")
	var fresh = reloaded(g)
	var plant = fresh.buildings[i]
	expect(plant.upgrade.cost == D.cost(plant) and plant.upgradeQueue == [D.cost(plant, 2)],
		"factory keeps both prices across a new save")
	var snap = g.save()
	var item = snap.buildings[0]
	item.upgrade.erase("cost")
	item.upgradeQueue = [75]
	item.spent = D.types.ammo.cost + 50 + 75
	snap.stock.metal = 275
	var invalid = snap.duplicate(true)
	invalid.buildings[0].spent -= 1
	expect(Battle.restore(invalid) == null, "pre-curve factory must cover the original prices")
	var legacy = Battle.restore(snap)
	expect(legacy and legacy.stock.metal == 275, "restore old paid queue without repricing")
	if not legacy:
		return
	var original = legacy.buildings[i]
	expect(Build.refund(legacy, original) == ceili((D.types.ammo.cost + 50) * D.rules.refund) + 75,
		"sell returns the original waiting fee")
	ticks(legacy, 90)
	expect(original.level == 2 and original.upgrade.cost == 75 and legacy.stock.metal == 275,
		"start second job at its old price without charging again")
	legacy = reloaded(legacy)
	ticks(legacy, 180)
	expect(legacy.buildings[i].level == 3 and legacy.stock.metal == 275, "complete old factory orders")


func malformed():
	var g = setup("ammo")
	var i = D.cell(-2, 0)
	g.upgrade(i)
	g.upgrade(i)
	var snap = g.save()
	var job = snap.buildings[0]
	job.erase("upgrade")
	expect(Battle.restore(snap) == null, "orphaned factory queue")
	snap = g.save()
	snap.coreLevel = 2
	snap.buildings[0].upgradeQueue.append(D.cost({"type": "ammo", "level": 3}))
	snap.buildings[0].spent += snap.buildings[0].upgradeQueue.back()
	expect(Battle.restore(snap) == null, "factory limit after invalid matrix count normalizes")
	g = setup("rail")
	g.upgrade(i)
	g.upgrade(i)
	snap = g.save()
	job = snap.buildings[0]
	job.spent -= job.upgrade.cost
	expect(Battle.restore(snap) == null, "active job and pending fees must both be paid")
	snap = g.save()
	snap.buildings[0].level = 3
	expect(Battle.restore(snap) == null, "active job duration matches its level")
	snap = g.save()
	snap.buildings[0].erase("skills")
	expect(Battle.restore(snap) == null, "queued tower must keep its choice history")
	g = setup("arc")
	g.upgrade(i)
	g.upgrade(i)
	g.upgrade(i)
	ticks(g, 156)
	expect(g.guns[0].get("upgrade", {}).get("remaining") == 4.8 and D.choices(g.guns[0]),
		"active job and specialisation pending before impact")
	Hull.shock(g, -2, 0, .1, g.guns[0].hp)
	ticks(g, 2)
	g = reloaded(g)
	expect(g and not g.guns and not g.buildings.has(i), "lost tower stays gone on reload")
	if g:
		expect(g.choose(i, "frost") != "" and g.upgrade(i) != "", "no order on missing site")
		g.loadout.towers = ["arc"]
		var before = g.stock.metal
		expect(not g.build(i, "arc") and before - g.stock.metal == D.types.arc.cost, "pay full price")
		ticks(g, 180)
		expect(g.guns.size() == 1 and g.guns[0].level == 1 and not D.choices(g.guns[0]),
			"fresh tower inherits neither job nor specialisation")
	var other = setup("arc")
	other.upgrade(i)
	other.upgrade(i)
	ticks(other, 156)
	expect(not other.upgrade(i) and not other.upgrade(i), "buy new levels with a pending skill")
	ticks(other, 23)
	var remaining = other.guns[0].upgrade.remaining
	expect(
		not other.choose(i, "frost") and remaining == other.guns[0].upgrade.remaining,
		"choosing during work preserves time"
	)


func _init():
	tower()
	factories()
	money()
	lifecycle()
	prepaid_industry()
	malformed()
	print("PASS" if not failures else "FAIL", " ", checks, " refit checks, ", failures, " failures")
	quit(1 if failures else 0)
