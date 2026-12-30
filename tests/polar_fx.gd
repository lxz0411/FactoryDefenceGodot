## Exercise authored screens and live pools; an optional capture path records
## the real views at the current window size. No user profile is touched.
extends "res://tests/driver.gd"
const Hull := preload("res://sim/maintenance.gd")
const Arms := preload("res://sim/weapons.gd")
const Cold := preload("res://sim/cryogenics.gd")
var g


func spawn(id: String, x: int, z: int):
	g.spawn({"type": id, "source": D.cell(x, z), "offset": 0., "v": 1.})
	return g.enemies.back()


func aim(x: float, z: float, zoom: float, tilt := .87, heading := .3):
	w.rig.zoom = zoom
	w.rig.yaw = heading
	w.rig.pitch = tilt
	w.rig.pan_to(Vector2(x, z))


func frame(id: String, seconds := .11):
	app.consume()
	for step in 5:
		w.render(g, seconds / 5., m.world_state(seconds / 5.))
		app.hud.refresh(m, w, seconds / 5.)
		await frames(1)
	await shot(id)


func win_blueprint(mode: String, id: String):
	var wave = D.data.waves.size()
	var stage = Battle.new(741, mode)
	app.replace(stage)
	stage.wave = wave - 1
	stage.plan = Battle.Waves.plan(mode, 741, wave)
	stage.start_wave()
	stage.elapsed = 300.
	stage.spawned = stage.plan.count
	for item in stage.plan.list:
		if item.type == D.data.stages[mode].boss:
			stage.spawn(item)
			break
	var boss = stage.enemies.back()
	Arms.hit(stage, boss, 10. * boss.max, null, 0., "physical")
	stage.step()
	app.consume()
	await frames(12)
	var reward = app.dialogs.get_node("Report/Reward")
	check(m.modal == "result" and reward.is_visible_in_tree(), "victory prize " + mode)
	check(app.profile.owns(id) and stage.trophy == id, "boss trophy " + id)
	check(D.types[id].name + "的蓝图" in reward.get_node("Item").text, "blueprint name")
	check(
		reward.get_node("Plan/Tower").texture == load("res://assets/hud/thumb/" + id + ".png"), "reward art"
	)
	await shot("polar-won-" + id)
	tap(app.dialogs.get_node("Report/Footer/Levels"))
	await frames(4)
	check(m.levels and not m.modal, "back to stages")
	check(not app.levels.cards[D.STAGES.find(mode)].get_node("Choose/Reward").visible, "claim cleared")


func run():
	app.profile.grant("academy")
	key(KEY_ENTER)
	move(Vector2.ONE)
	await frames(6)
	await shot("polar-locked")
	app.sortie("campaign")
	await frames(14)
	check(app.deployment.locked.size() == 2, "two unrecovered blueprints")
	var locked = app.deployment.tablet.get_node("Kit/Towers/Cards/Cryo")
	move(locked.get_global_rect().get_center())
	await frames(3)
	await shot("polar-blueprints")
	app.deployment_action("back")
	await win_blueprint("campaign", "quake")
	await win_blueprint("dunes", "cryo")
	app.refresh()
	move(Vector2.ONE)
	await frames(6)
	await shot("polar-select")
	app.sortie("polar")
	await frames(16)
	check("cryo" in app.deployment.kit.towers and not app.deployment.locked, "cryo equipped")
	await shot("polar-tablet")
	app.deployment_action("start")
	await frames(5)
	if app.deploying:
		app.deployment_action("skipEntry")
	await frames(3)
	check(m.game.mode == "polar" and not app.deploying, "deploy to shelf")
	app.set_process(false)
	g = Battle.new(1234, "polar")
	app.replace(g)
	m.prefs.paths = false
	m.prefs.labels = false
	move(Vector2(1, 1))
	aim(0, 0, 1.)
	await frame("polar-coast")
	check(
		w.get_node("Atmosphere/Shelf").visible and not w.get_node("Atmosphere/Ground").visible,
		"snow / water shader"
	)
	key(KEY_O)
	await frames(1)
	check(m.tool == "cryo", "new shortcut")
	var coast := D.cell(3, 0)
	move(cell(coast))
	app.advance_battle(0.)
	await frame("polar-preview")
	var material: ShaderMaterial = w.get_node("Atmosphere/Shelf").material_override
	check(material.get_shader_parameter("preview_tile") == Vector2(3, 0), "preview follows the cursor")
	check(material.get_shader_parameter("freeze_radius_sq") == 10., "preview includes the third tile")
	app.orders.cancel()
	var sea := D.cell(5, 0)
	var lost := D.cell(6, 2)
	check(g.build(coast, "cryo").is_empty(), "frozen bridge")
	check(g.build(sea, "cryo").is_empty(), "self-sustaining island")
	check(g.build(lost, "gun").is_empty(), "asset on island")
	check(g.build(D.cell(4, -1), "wall").is_empty(), "cryo wall")
	var a = g.buildings[coast]
	var b = g.buildings[sea]
	a.level = 10
	a.skills = ["permafrost", "supercool", "diamond"]
	b.level = 10
	b.skills = ["brittle", "nitrogen", "hail"]
	g.update_world(true)
	g.seen.fill(1)
	g.vision_revision += 1
	g.revision += 1
	g.stock.power = g.cap.power
	aim(3.9, 0, 1.89)
	await frame("polar-bank", 1.1)
	check(w.swarm.buffers["ice-crystal"].n == 1, "diamond rises over one tower")
	aim(0, 0, .28, PI / 2., 0.)
	await frame("polar-map")
	aim(16.9, -16., 1.43)
	await frame("polar-whirlpool")
	g.phase = "combat"
	g.wave = 15
	g.plan = Battle.Waves.plan("polar", 1234, 15)
	g.spawned = 7
	var swimmer = spawn("skimmer", 7, -3)
	var target = spawn("shellback", 3, -1)
	var singer = spawn("siren", 5, 1)
	var spirit = spawn("specter", 3, 1)
	check(g.submerged(swimmer) and not g.submerged(singer), "shoreline status")
	aim(3.8, 0, 1.8, .68)
	g.move(0.)
	await frame("polar-contacts")
	var contact_list = app.hud.dashboard.get_node("Contacts")
	for id in ["skimmer", "shellback", "siren", "specter"]:
		var badge = contact_list.get_node(id.capitalize())
		check(badge.is_visible_in_tree(), "marine contact " + id)
		check(badge.get_node("Portrait").texture.resource_path.ends_with("/" + id + ".png"), "portrait " + id)
		badge.pressed.emit()
		await frames(2)
		check(m.modal == "enemy" and m.page == id and m.profile.contacts[id].read, "dossier " + id)
		if id == "siren":
			await frames(4)
			await shot("polar-siren")
		app.close_dialog()
		await frames(1)
	check(not contact_list.visible, "all dossiers acknowledged")
	a.cd = 1.2
	await frame("polar-crystal")
	a.cd = 0.
	Arms.fire(g, a, target, 3, 0)
	await frame("polar-shatter", .19)
	check(w.swarm.buffers["ice-crystal"].n == 0 and spirit.has("chill"), "tower shatters and chills")
	b.hailCharge = 20
	b.nitrogenCount = 2
	Arms.fire(g, b, singer, 5, 0)
	await frame("polar-hail", .16)
	check(w.get_node("Effects").departures.buffers.hailstone.n == 1, "solid hail projectile")
	check(singer.has("frozen"), "enemy frozen")
	Hull.shock(g, singer.x, singer.z, 1.5, 30, false, true)
	await frame("polar-blast", .27)
	check(
		g.buildings[lost].has("dragUntil") and not b.has("dragUntil"), "siren chills only susceptible towers"
	)
	g.enemies.clear()
	var boss = spawn("leviathan", 8, -2)
	check(g.submerged(boss), "leviathan starts beyond the new ice edge")
	boss.gate = g.nests[1].i
	aim(7., -1.4, 1.32, .73)
	await frame("polar-surf", .95)
	Cold.armor(g, boss, 30.)
	await frame("polar-armor", .35)
	var meter = app.hud.dashboard.get_node("Boss")
	check(meter.visible and meter.get_node("Stats/Track/Frost").visible, "frost track")
	check(
		meter.get_node("Stats/Row").get_global_rect().end.x <= meter.get_global_rect().end.x + 1,
		"health fits"
	)
	Arms.hit(g, boss, boss.max * .1, null, 1., "physical")
	await frame("polar-breach", .23)
	check(boss.has("iceLock") and not meter.get_node("Stats/Track/Frost").visible, "broken shell")
	g.enemies.clear()
	g.phase = "prep"
	aim(5.7, 1.2, 1.97, .84)
	check(g.sell(sea).is_empty(), "remove offshore tower")
	g._finish_preparation(4.35)
	await frame("polar-melting", .83)
	check(g.ice[lost] > g.time and g.buildings.has(lost), "last moment")
	var tags = app.hud.dashboard.get_node("Labels/Names").get_children()
	check(
		tags.any(func(tag): return tag.visible and "融冰 1 秒" in tag.get_node("Title").text),
		"last second warning"
	)
	g._finish_preparation(.66)
	await frame("polar-sinking", .34)
	check(not g.buildings.has(lost) and not g.ice.has(lost), "sunken")
	var splashes = w.get_node("Effects").combat.anim.filter(func(e): return e.kind == "splash")
	check(splashes.size() == 1 and splashes.front().i == lost, "one wave, only over sunken equipment")
	check(w.get_node("Effects/Breakup").active.gun[0].sink == 1., "pool uses submerged pose")
	await frame("polar-restored", 1.4)
	check(w.get_node("Effects/Breakup").active.is_empty(), "all poses retired")
