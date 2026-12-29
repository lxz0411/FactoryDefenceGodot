## The live turntable must show eleven self-contained views even after a reload.
extends "res://tests/driver.gd"


func check_captions(desk):
	for page in [desk.get_node("Tablet"), desk.get_node("Portrait")]:
		for card in page.get_node("Kit/Towers/Cards").get_children():
			var id = card.get_meta("unit")
			check(card.get_node("Name").text == D.types[id].name, "tower name " + id)
			check(not card.has_node("Details"), "only the name below " + id)
		for card in page.get_node("Kit/Tactics/Cards").get_children():
			check(not card.get_node("Details").text.is_empty(), "tactic details " + card.name)


func run():
	var desk = app.deployment
	var arm = desk.get_node("Armory")
	var lens = arm.get_node("Lens")
	key(KEY_ENTER)
	key(KEY_ENTER)
	await frames(5)
	var page = desk.tablet
	var cards = page.cards
	check_captions(desk)
	check(cards.size() == 11 and arm.get_node("Models").get_child_count() == 11, "eleven facilities")
	check(
		page.get_global_rect().grow(0.1).encloses(page.get_node("Footer/Launch").get_global_rect()),
		"launch stays inside"
	)
	for i in cards.size():
		var c = cards[i]
		var key_name = c.get_meta("unit")
		var model = arm.get_node("Models/" + key_name.capitalize())
		var column = i if i < 6 else i - 6
		var row = 0 if i < 6 else 1
		var loc = lens.unproject_position(model.global_position)
		check(
			absf(loc.x - 384 * (0.5 + column)) < 60.0 and absf(loc.y - 288 * (0.5 + row)) < 125.0,
			"center " + key_name
		)
		check(page.get_global_rect().encloses(c.get_global_rect()), "card fits " + key_name)
		check(
			not c.has_node("Tick") and not c.has_node("Check") and not c.has_node("Empty"),
			"no checkboxes " + key_name
		)
		check(c.get_node("Model").size.y < 118.0, "compact preview " + key_name)
		check(not c.get_global_rect().intersects(page.get_node("Footer").get_global_rect()), "clear of slots")
		check(
			not c.get_node("Cost").get_global_rect().intersects(c.get_node("Lock").get_global_rect()),
			"lock clear of price " + key_name
		)
		check(
			c.get_node("Model").material.get_shader_parameter("table") == arm.get_texture(),
			"linked " + key_name
		)
	if shots:
		await RenderingServer.frame_post_draw
		var art = arm.get_texture().get_image()
		art.save_png(shots + "/armory" + suffix + ".png")
		for i in cards.size():
			var bounds = (
				art
				. get_region(Rect2i((i if i < 6 else i - 6) * 384, (0 if i < 6 else 1) * 288, 384, 288))
				. get_used_rect()
			)
			check(
				bounds.size.x > 90 and bounds.size.y > 90 and Rect2i(2, 2, 380, 284).encloses(bounds),
				"visible and uncropped " + str(i) + str(bounds)
			)
	await shot("tablet-training")
	move(cards[1].get_global_rect().get_center())
	await frames(26)
	check(arm.inspecting == "mortar" and arm.angle > 0, "hover rotates mortar")
	await shot("tablet-inspect")
	tap(cards[0])
	check(desk.kit.towers.has("gun"), "required unit locked")
	var row = page.get_node("Footer/Tactics/Slots")
	var guns = page.get_node("Footer/Towers/Slots")
	check(row.get_child_count() == 4 and guns.get_child_count() == 4, "four slots per group")
	for rack in [guns, row]:
		for button in rack.get_children():
			check(page.get_global_rect().encloses(button.get_global_rect()), "slot inside frame")
			check(
				not button.get_global_rect().intersects(page.get_node("Footer/Launch").get_global_rect()),
				"slot clear of launch"
			)
	for index in [0, 1]:
		var fixed = ["wall", "beacon"][index]
		var button = row.get_child(index)
		check(cards[6 + index].get_node("Lock").visible and button.get_node("Lock").visible, "fixed " + fixed)
		tap(button)
		tap(cards[6 + index])
		check(button.unit == fixed and fixed in desk.kit.tactics, "mandatory unit retained")
	tap(cards[10])
	check(not desk.kit.tactics.has("repair") and "选满" in page.get_node("Kit/Hint").text, "capacity")
	tap(row.get_child(2))
	check(row.get_child(2).unit == "" and row.get_child(3).unit == "charge", "clear only selected socket")
	check(page.get_node("Kit/Tactics/Count").text == "3", "three of four")
	await shot("tablet-empty")
	tap(cards[10])
	check(row.get_child(2).unit == "repair" and row.get_child(3).unit == "charge", "fill free slot")
	check(desk.kit.tactics.size() == 4, "only two additional tactics")
	move(Vector2(1, 1))
	await frames(3)
	check(arm.inspecting == "" and arm.angle == 0, "stop and reset")
	check(desk.kit.tactics.has("repair") and not desk.kit.tactics.has("depot"), "swap equipment")
	tap(page.get_node("Header/Back"))
	await frames(2)
	check(not app.deploying and m.levels, "back to levels")
	desk.reduced = true
	app.sortie("academy")
	await frames(3)
	var button_model = desk.tablet.cards[1]
	move(button_model.get_global_rect().get_center())
	await frames(4)
	check(
		arm.angle == 0 and not button_model.get_node("Model").material.get_shader_parameter("motion"),
		"reduced motion"
	)
	desk.reduced = false
	desk.open("campaign", m.profile)
	desk._toggle("quake")
	check("蓝图" in page.get_node("Kit/Hint").text and "quake" not in desk.kit.towers, "locked schematic")
	m.profile.grant("campaign")
	desk.open("campaign", m.profile)
	move(Vector2(1, 1))
	await frames(4)
	check(desk.kit.tactics == ["wall", "beacon", "depot", "charge"], "campaign locks wall and beacon")
	check(
		not desk.tablet.has_node("Footer/Wall") and not desk.tablet.has_node("Footer/Space"),
		"no design notes"
	)
	check_captions(desk)
	await shot("tablet-campaign")
	tap(guns.get_child(0))
	check("gun" not in desk.kit.towers, "remove a tower via its slot")
	tap(cards[0])
	check(guns.get_child(0).unit == "gun", "return tower to empty slot")
	tap(cards[4])
	check(not "quake" in desk.kit.towers and "选满" in page.get_node("Kit/Hint").text, "four defense limit")
	tap(guns.get_child(3))
	tap(cards[4])
	await frames(4)
	check(guns.get_child(3).unit == "quake" and "quake" in desk.kit.towers, "fifth tower fits fourth socket")
	check(arm.inspecting == "quake" and arm.angle > 0, "inspect quake")
	await shot("tablet-seismic")
	if shots:
		for j in 12:
			arm.turn(TAU / 12 / .83)
			await RenderingServer.frame_post_draw
			var tile = arm.get_texture().get_image().get_region(Rect2i(1536, 0, 384, 288))
			check(Rect2i(2, 2, 380, 284).encloses(tile.get_used_rect()), "quake rotation clear " + str(j))
	var old = Battle.new(712, "campaign", {"tactics": ["depot", "repair", "charge"]})
	check(
		old.loadout.tactics == ["wall", "beacon", "depot", "repair"], "new locks also enforced without tablet"
	)
	var snap = old.save()
	snap.loadout.tactics = ["repair", "charge"]
	var prior = Battle.restore(snap)
	check(
		prior and prior.loadout.tactics == ["wall", "beacon", "repair", "charge"],
		"legacy loadout normalization"
	)
	m.profile.grant("dunes")
	desk.open("dunes", m.profile)
	await frames(3)
	check(desk.tablet.get_node("Footer/Launch/Title").text == "开始战役", "new campaign label")
	for c in desk.tablet.cards:
		var required = c.get_meta("unit") in ["wall", "beacon"]
		check(c.get_node("Lock").visible == required, "only required tactics locked")
	check(desk.kit == D.kit_for("dunes"), "new campaign uses its own defaults")
	await shot("tablet-dunes")
	desk.open("polar", m.profile)
	await frames(3)
	check("cryo" in desk.kit.towers and desk.kit.towers.size() == 4, "coastal roster")
	check(desk.tablet.get_node("Intel/Size").text == "43 × 43", "polar map extent")
	await shot("tablet-polar")
