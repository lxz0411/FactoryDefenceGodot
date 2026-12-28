extends "res://tests/driver.gd"


func run():
	app.set_process(false)
	var archive = app.dialogs.get_node("Archive")
	var settings = app.dialogs.get_node("Settings")
	var title = app.title.get_node("Operations")
	check(title.get_child_count() == 4 and title.has_node("Exit"), "four menu actions including exit")
	check(
		not app.title.has_node("System/Sound/Hint") and not title.has_node("Levels/Key"), "no shortcut tags"
	)
	await shot("archive-title")
	tap(title.get_node("Load"))
	await frames(16)
	check(m.modal == "archive" and app.dialogs.active == archive, "open archive from title")
	check(archive.cards.size() == 6 and archive.selected == 1, "six slots, first active")
	check(archive.get_node("Details/Manual").disabled, "no manual yet")
	for child in archive.cards:
		check(archive.get_global_rect().encloses(child.get_global_rect()), "row fits dialog")
	await shot("archive-empty")
	tap(archive.cards[1])
	check(archive.selected == 2 and archive.get_node("Details/Continue").text == "创建玩家", "select empty slot")
	archive.editor.text = "北辰"
	tap(archive.get_node("Details/Continue"))
	await frames(3)
	check(
		m.profile.number == 2 and app.profile == m.profile and m.profile.display_name() == "北辰", "new player"
	)
	check(
		m.levels and m.in_menu and not m.modal and app.levels.profile == m.profile,
		"open levels on new player"
	)
	m.profile.grant("academy")
	m.profile.encounter("swift", 44)
	app.replace(Battle.new(102, "campaign"))
	key(KEY_ENTER)
	for j in 15:
		app.advance_battle(0.2)
	var time = m.game.time
	key(KEY_ESCAPE)
	await frames(14)
	tap(settings.get_node("Saves/Save"))
	check(m.profile.bookmark.mode == "campaign" and settings.manual_saved, "manual save")
	await shot("archive-settings")
	key(KEY_ESCAPE)
	app.advance_battle(0.31)
	check(m.game.time > time, "battle continued")
	key(KEY_ESCAPE)
	await frames(15)
	tap(settings.get_node("Saves/Load"))
	await frames(15)
	check(
		m.modal == "archive" and archive.selected == 2 and not archive.get_node("Details/Manual").disabled,
		"read from settings"
	)
	await shot("archive-active")
	key(KEY_ESCAPE)
	check(m.modal == "settings", "escape back to settings")
	await frames(14)
	tap(settings.get_node("Saves/Load"))
	await frames(15)
	tap(archive.get_node("Details/Manual"))
	await frames(3)
	check(
		m.paused and m.game.time == time and m.game.phase == "combat" and not m.modal,
		"manual combat restore starts paused"
	)
	app.open_menu()
	tap(title.get_node("Load"))
	await frames(15)
	tap(archive.cards[0])
	tap(archive.get_node("Details/Continue"))
	await frames(3)
	check(
		(
			m.profile.number == 1
			and m.profile.cleared == 0
			and not m.profile.contacts
			and not m.profile.bookmark
		),
		"switch back without data bleed"
	)
	app.show_levels(false)
	tap(title.get_node("Load"))
	await frames(15)
	tap(archive.cards[1])
	tap(archive.get_node("Details/Continue"))
	check(
		m.profile.number == 2 and m.profile.cleared == 1 and m.game.time == time and m.paused,
		"automatic combat resume"
	)
	check(
		m.profile.contacts.has("swift") and m.game.seed_value == 102, "contact and stage survive two switches"
	)
	await frames(3)
	await shot("archive-restored")
