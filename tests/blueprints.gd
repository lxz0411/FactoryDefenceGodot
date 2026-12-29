## Real boss kills and disk round-trips for each stage reward. The parent
## creates one unique, empty user:// directory and removes only its files.
extends "res://tests/profile.gd"
const Arms := preload("res://sim/weapons.gd")


func defeat_boss(mode: String):
	var g = Battle.new(741, mode)
	g.plan = Battle.Waves.plan(mode, 741, D.data.waves.size())
	g.wave = D.data.waves.size() - 1
	g.start_wave()
	g.elapsed = 300.
	g.spawned = g.plan.count
	var type = D.data.stages[mode].boss
	var wave_boss = g.plan.list.filter(func(item): return item.type == type)
	check(wave_boss.size() == 1, "one stage boss")
	g.spawn(wave_boss[0])
	var boss = g.enemies.back()
	Arms.hit(g, boss, 1., null, 0., "physical")
	check(not g.trophy, "no item before killing " + type)
	Arms.hit(g, boss, 10. * boss.max, null, 0., "physical")
	Arms.hit(g, boss, 10. * boss.max, null, 0., "physical")
	check(g.kills == 1, "boss credited once")
	g.step()
	check(g.phase == "victory", "end of " + mode)
	return g


func exercise(dir: String):
	var p = Profile.new(dir)
	p.grant("academy")
	var loadout = {"towers": ["cryo", "quake", "gun", "arc"]}
	check(not p.blueprints and not p.owns("quake") and not p.owns("cryo"), "fresh owner")
	check(p.kit_for("campaign", loadout).towers == ["gun", "arc"], "cannot inject locked towers")
	for mode in ["campaign", "dunes", "polar"]:
		var g = defeat_boss(mode)
		var events = g.drain().filter(func(e): return e.kind == "blueprint")
		var id = D.BLUEPRINTS.get(mode, "")
		check(g.trophy == id, "right reward for " + mode)
		check(events.size() == int(id != ""), "one item, including multi-hit")
		if id:
			check(events[0].id == id and p.award(events[0].id), "event equips " + id)
			check(not p.award(id), "idempotent event")
		check(p.save(g), "write " + mode)
		p = Profile.new(dir)
		check(p.invalid.is_empty() and p.slots.has(mode), "readable file " + mode)
		if not p.slots.has(mode):
			return
		check(p.slots[mode].trophy == id, "trophy restored " + mode)
		check(p.cleared == D.STAGES.find(mode) + 1, "next stage")
		check(p.owns("quake") and p.owns("cryo") == (mode != "campaign"), "ordered rewards")
		check(p.blueprints.size() == (1 if mode == "campaign" else 2), "each item unique")
		check(not Profile.new("", 2).owns("quake"), "independent player")
	check(p.kit_for("polar", loadout).towers == loadout.towers, "both equip on next deployment")
	var broken = p.slots.campaign.save()
	broken.trophy = "cryo"
	check(Battle.restore(broken) == null, "incorrect award rejected")
	# A new profile may survive a breach. It can advance without the drop,
	# and must not be mistaken for a legacy file on the next launch.
	var miss = Profile.new("")
	miss.grant("academy")
	var g = Battle.new(99, "campaign")
	g.wave = 15
	g.phase = "victory"
	miss.finish(g)
	check(miss.allowed("dunes") and not miss.owns("quake"), "no award on boss breach")
	for stage in D.STAGES:
		DirAccess.remove_absolute(dir.path_join(stage + ".json"))
	check(miss.save_progress() and p.write("progress", miss.read("progress")), "store empty drops")
	check(not Profile.new(dir).owns("quake"), "empty remains empty")
	for value in [1, 2, 3]:
		check(p.write("progress", {"layout": 2, "cleared": value}), "pre-ice profile")
		var migrated = Profile.new(dir)
		check(migrated.owns("quake") == (value >= 2), "legacy first map")
		check(migrated.owns("cryo") == (value >= 3), "legacy second map")
		check(
			migrated.save_progress() and Profile.new(dir).blueprints == migrated.blueprints,
			"stable migration"
		)
