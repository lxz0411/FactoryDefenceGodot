## Exercise the same pooled track across maps, ranks, damage and despawns.
## Fractions are checked in physical pixels so small windows catch vanishing bars.
extends "res://tests/driver.gd"
const Waves := preload("res://sim/waves.gd")
const Kind = preload("res://ui/hud/health.gd").Kind
const Read := preload("res://ui/readout.gd")


func run():
	app.set_process(false)
	m.prefs.reduced = true
	var labels = app.hud.dashboard.get_node("Labels")
	var gauges = labels.get_node("Gauges")
	var first
	var seen := {}
	var samples := 0
	var smallest := 200.0
	for item in [["academy", 2], ["academy", 5], ["campaign", 5], ["campaign", 15], ["dunes", 3], ["dunes", 15], ["polar", 15]]:
		var g = Battle.new(712, item[0])
		g.wave = item[1]
		g.plan = Waves.plan(g.mode, g.seed_value, g.wave)
		g.phase = "combat"
		if g.teaching:
			g.lesson = "battle"
		app.replace(g)
		await frames(2)
		w.rig.pan_to(Vector2(0, -3))
		for species in g.plan.mix:
			seen[species] = true
			g.spawn({"type": species, "source": D.cell(0, -3), "v": 0.0, "offset": 0.0})
			g.spawned = 1
			var enemy = g.enemies[0]
			var kind := Kind.BOSS if D.boss(species) else (Kind.ELITE if D.elite(species) else Kind.ORDINARY)
			var caption: String = "%s %d %s" % [g.mode, g.wave, species]
			for ratio in [1.0, 0.5, 0.001]:
				enemy.hp = enemy.max * ratio
				labels.refresh(m, w, {})
				if not labels.bar_count:
					check(false, "Missing bar for " + caption)
					return
				var bar = gauges.get_child(0)
				if first == null:
					first = bar
				check(bar == first and bar.visible and bar.kind == kind, "reuse and rank " + caption)
				var scale_px: float = root.size.x / app.hud.size.x
				var fill = bar.get_node("Fill")
				var width: float = fill.size.x * fill.scale.x * scale_px
				var height: float = fill.size.y * scale_px
				smallest = minf(smallest, width)
				check(
					width >= 0.95 and height >= 3.3,
					"visible fill %s at %s = %s x %s" % [caption, ratio, width, height]
				)
				if ratio >= 0.5:
					check(absf(width / (bar.size.x * scale_px) - ratio) < 0.001, "current ratio " + caption)
				check(is_equal_approx(Read.wave(g).fraction, 1.0), "remaining wave still full")
				samples += 1
			enemy.hp = enemy.max
			g.time += 1.05
			labels.refresh(m, w, {})
			check(first.visible == (g.teaching or kind != Kind.ORDINARY), "arrival visibility " + caption)
			g.enemies.clear()
			labels.refresh(m, w, {})
			check(not first.visible and not labels.bar_count, "retire " + caption)
			check(
				is_equal_approx(Read.wave(g).fraction, 1.0 - 1.0 / g.plan.count),
				"wave decremented " + caption
			)
	check(seen.size() == D.bugs.size(), "all species including swimmers")
	check(gauges.get_child_count() == 1, "single pooled template across waves")
	print(
		"Health samples ",
		samples,
		" in ",
		root.size,
		" minimum width ",
		smallest,
		" px, screen scale ",
		1.0 / labels.pixel
	)
