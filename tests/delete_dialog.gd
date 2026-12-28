## Exercise the authored archive, including cancellation and a live battle.
extends "res://tests/driver.gd"
var archive
var confirm
var erase
var enter
var name_field


func run():
	app.set_process(false)
	archive = app.dialogs.get_node("Archive")
	erase = archive.get_node_or_null("Details/Delete")
	enter = archive.get_node("Details/Continue")
	name_field = archive.editor
	confirm = app.dialogs.get_node_or_null("DeletePlayer")
	check(erase and confirm, "archive has a delete action and confirmation dialog")
	if not erase or not confirm:
		return
	var original = app.profile
	original.grant("academy")
	original.encounter("crawler", 54)
	original.prefs.music = 34
	original.pin(Battle.new(113, "campaign"))
	tap(app.title.get_node("Operations/Load"))
	await frames(14)
	check(erase.is_visible_in_tree() and not erase.disabled, "deletion is offered for a used slot")
	check(archive.get_global_rect().encloses(erase.get_global_rect()), "delete inside archive")
	for path in ["Name", "Manual", "Continue", "Tip", "Back", "Info"]:
		check(
			not erase.get_global_rect().intersects(archive.get_node("Details/" + path).get_global_rect()),
			"delete separated from " + path
		)
	tap(archive.cards[1])
	check(erase.disabled or not erase.visible, "no deleting empty slots")
	name_field.text = "北辰"
	tap(enter)
	await frames(2)
	m.profile.grant("academy")
	m.profile.pin(Battle.new(327, "campaign"))
	app.show_levels(false)
	tap(app.title.get_node("Operations/Load"))
	await frames(15)
	tap(archive.cards[0])
	name_field.text = "未保存的名字"
	app.command("confirmDeletePlayer")
	check(app.players.exists(1) and m.modal == "archive", "no deletion without a prompt")
	tap(erase)
	await frames(15)
	check(m.modal == "deletePlayer" and confirm.visible and not archive.visible, "confirmation is modal")
	check(confirm.get_node("Footer/Cancel").has_focus(), "cancel focused by default")
	check(
		"01" in confirm.get_node("Question").text and "玩家 01" in confirm.get_node("Player").text,
		"show actual saved identity"
	)
	check(app.players.exists(1) and original.bookmark.mode == "campaign", "prompt is not destructive")
	check(Rect2(Vector2.ZERO, app.dialogs.size).encloses(confirm.get_global_rect()), "confirmation fits")
	await shot("delete-warning")
	key(KEY_ESCAPE)
	await frames(14)
	check(
		m.modal == "archive" and archive.selected == 1 and name_field.text == "未保存的名字",
		"Esc restores selection and draft"
	)
	tap(erase)
	await frames(14)
	key(KEY_ENTER)
	await frames(14)
	check(m.modal == "archive" and app.players.exists(1), "Enter on safe default cancels")
	tap(erase)
	await frames(15)
	click(Vector2(3, 3))
	await frames(15)
	check(m.modal == "archive" and app.players.exists(1), "outside click cancels")
	tap(erase)
	await frames(14)
	tap(confirm.get_node("Footer/Confirm"))
	await frames(14)
	check(m.modal == "archive" and archive.selected == 1 and enter.text == "创建玩家", "reusable immediately")
	check(
		(
			name_field.text == "玩家 01"
			and archive.get_node("Details/Manual").disabled
			and not app.players.exists(1)
		),
		"manual, draft and name cleared"
	)
	check(
		(
			m.profile.number == 2
			and app.profile == app.players.current
			and m.profile.pinned_battle().seed_value == 327
		),
		"other active profile intact"
	)
	await shot("delete-vacant")
	name_field.text = "晨曦"
	tap(enter)
	await frames(3)
	check(
		(
			m.levels
			and m.profile.number == 1
			and m.profile.display_name() == "晨曦"
			and not m.profile.cleared
			and not m.profile.slots
			and not m.profile.contacts
			and not m.profile.bookmark
		),
		"new player clean"
	)
	m.profile.grant("academy")
	app.replace(Battle.new(422, "campaign"))
	key(KEY_ENTER)
	app.advance_battle(.42)
	key(KEY_ESCAPE)
	await frames(15)
	tap(app.dialogs.get_node("Settings/Saves/Load"))
	await frames(15)
	tap(erase)
	await frames(14)
	check("当前战局" in confirm.get_node("Detail").text, "live game consequence stated")
	await shot("delete-live")
	tap(confirm.get_node("Footer/Cancel"))
	await frames(14)
	check(
		not m.in_menu and m.game.seed_value == 422 and m.page == "settings",
		"live game and return location kept"
	)
	tap(erase)
	await frames(14)
	tap(confirm.get_node("Footer/Confirm"))
	await frames(14)
	check(
		m.modal == "archive" and m.in_menu and not m.levels and m.profile.number == 0,
		"leave deleted battle, no automatic switch"
	)
	check(
		(
			app.profile == app.players.current
			and app.profile == m.profile
			and m.game == app.vista
			and app.title.visible
		),
		"all references leave deleted game"
	)
	app.save_game()
	check(
		not app.players.exists(1) and app.players.overview(2).last_stage == "campaign",
		"no autosave resurrection"
	)
	key(KEY_ESCAPE)
	await frames(2)
	check(
		not m.modal and app.title.visible and "00" not in app.title.get_node("Saving/Caption").text,
		"clean title without a player"
	)
	tap(app.title.get_node("Operations/Levels"))
	await frames(15)
	check(m.modal == "archive" and not m.levels, "choose or create player before playing")
	tap(archive.cards[1])
	tap(erase)
	await frames(15)
	tap(confirm.get_node("Footer/Confirm"))
	await frames(15)
	check(archive.get_node("Count").text == "00 / 06" and archive.selected == 2, "remove last slot")
	await shot("delete-empty")
	name_field.text = "新指挥官"
	tap(enter)
	await frames(3)
	check(
		m.levels and m.profile.number == 2 and m.profile.display_name() == "新指挥官",
		"create after deleting final slot"
	)
	check(
		not m.profile.resume("campaign") and not m.profile.bookmark and not m.profile.cleared, "no old saves"
	)
