## One entry point per stage. Cover actual button events, Escape, keyboard,
## focus containment and saved combat on both sides of a new deployment.
extends "res://tests/driver.gd"

const QUESTION := "当前有上次未结束的战斗，是否继续？"
var box
var start
var resume
var buttons


func select_stage(j: int):
	tap(buttons[j])
	move(Vector2(1, 1))
	await frames(15)


func highlighted() -> Array:
	var selected := []
	for j in buttons.size():
		var art = buttons[j].get_node("Art").material
		if art.get_shader_parameter("active") or art.get_shader_parameter("hover"):
			selected.append(j)
	return selected


func choice(mode: String) -> bool:
	var shown: bool = m.modal == "resumeBattle" and app.dialogs.visible and not app.deploying
	check(shown, "ask before loading " + mode)
	if not shown:
		return false
	check(box.is_visible_in_tree() and app.levels.is_visible_in_tree() and m.in_menu, "above levels")
	check(box.get_node("Question").text == QUESTION, "exact prompt")
	check(start.text == "重新开始" and resume.text == "继续游戏", "two choices")
	check(box.get_node("Stage").text == D.data.stages[mode].name, "correct stage")
	var game = m.profile.slots[mode]
	var state = "战斗中" if game.phase == "combat" else "备战中"
	check(box.get_node("Status").text == "第 %d 波　·　%s" % [game.plan.wave, state], "saved wave and phase")
	check(resume.has_focus(), "safe default")
	check(box.get_node("Footer").get_child_count() == 2, "no other footer actions")
	var area = Rect2(Vector2.ZERO, app.dialogs.size)
	check(area.encloses(box.get_global_rect()), "panel fits viewport")
	for child in [box.get_node("Question"), start, resume, box.get_node("Stage"), box.get_node("Status")]:
		check(box.get_global_rect().grow(1).encloses(child.get_global_rect()), "visible " + child.name)
		check(child.size.x >= child.get_combined_minimum_size().x, "no clipping " + child.name)
	check(start.get_global_rect().end.x <= resume.get_global_rect().position.x, "separate hit targets")
	return true


func new_kit(j: int) -> bool:
	var ready: bool = app.deploying and app.deployment.interactive and not m.modal
	check(ready, "direct fresh loadout for " + D.STAGES[j])
	if ready:
		check(app.deployment.mode == D.STAGES[j] and not app.dialogs.visible, "right loadout")
	return ready


func run():
	app.set_process(false)
	buttons = app.level_buttons()
	key(KEY_ENTER)
	move(Vector2(1, 1))
	await frames(5)
	check(m.levels and m.in_menu, "entered stage list")
	for name in ["Basin", "Dunes"]:
		check(not app.levels.has_node("Board/Footer/" + name), "retire standalone restart " + name)
	for button in buttons:
		check(not button.has_node("Action") and not button.has_node("Go"), "no redundant card action")
	await shot("stage-empty")
	await select_stage(1)
	check(not app.deploying and not m.modal, "locked card is inert")
	m.profile.grant("campaign")
	var battle = Battle.restore(D.load_json("res://tests/late_basin.json"))
	battle.start_wave()
	var dunes = Battle.restore(D.load_json("res://tests/dunes.json"))
	check(m.profile.pin(battle), "pin an independent manual snapshot")
	var pinned = m.profile.read("manual")
	m.profile.save(dunes)
	var other_stage = m.profile.read("dunes")
	app.refresh()
	await frames(4)
	await shot("stage-list")
	check(highlighted() == [2], "default points to recommended card")
	move(buttons[1].get_global_rect().get_center())
	await frames(2)
	check(highlighted() == [1], "hover replaces the recommendation")
	app.refresh()
	check(highlighted() == [1], "refresh keeps one highlight")
	root.gui_release_focus()
	check(highlighted() == [1], "hover survives the loss of keyboard focus")
	key(KEY_ENTER)
	move(Vector2(1, 1))
	await frames(15)
	check(m.page == "campaign", "Enter follows the highlighted card without keyboard focus")
	box = app.dialogs.get_node_or_null("ResumeBattle")
	check(box != null and m.modal == "resumeBattle", "unfinished campaign opens a choice")
	if not box or m.modal != "resumeBattle":
		return
	start = box.get_node("Footer/Restart")
	resume = box.get_node("Footer/Continue")
	if not choice("campaign"):
		return
	await shot("stage-click")
	tap(box.get_node("Question"))
	check(m.modal == "resumeBattle" and m.page == "campaign", "body never dismisses or triggers controls")
	check(m.profile.latest == "dunes" and m.profile.slots.campaign == battle, "modal never changes latest")
	key(KEY_LEFT)
	check(start.has_focus(), "left selects restart")
	key(KEY_RIGHT)
	check(resume.has_focus(), "right selects continue")
	for j in 5:
		key(KEY_TAB)
		check(box.is_ancestor_of(root.gui_get_focus_owner()), "tab cannot reach the level list")
	key(KEY_ESCAPE)
	await frames(2)
	check(not m.modal and not app.deploying and buttons[1].has_focus(), "escape restores the clicked card")
	check(highlighted() == [1], "one highlight after escape")
	await shot("stage-return")
	key(KEY_LEFT)
	check(highlighted() == [0] and buttons[0].has_focus(), "single keyboard focus")
	move(buttons[1].get_global_rect().get_center())
	await frames(2)
	check(highlighted() == [1] and buttons[1].has_focus(), "selection follows pointer after using arrows")
	move(Vector2(1, 1))
	key(KEY_ENTER)
	await frames(14)
	if not choice("campaign"):
		return
	click(Vector2(8, 8))
	await frames(2)
	check(not m.modal and m.levels and not app.deploying, "backdrop cancels")
	await select_stage(2)
	if not choice("dunes"):
		return
	await shot("stage-prep")
	tap(box.get_node("Close"))
	check(not m.modal and buttons[2].has_focus(), "close restores correct card")
	key(KEY_ENTER)
	await frames(14)
	if not choice("dunes"):
		return
	key(KEY_ENTER)
	await frames(3)
	check(
		m.game == dunes and not m.in_menu and not m.modal and not app.deploying, "resume saved prep directly"
	)
	app.open_menu(true)
	var before = battle.save()
	await select_stage(1)
	if not choice("campaign"):
		return
	tap(start)
	await frames(4)
	if not new_kit(1):
		return
	check(m.profile.slots.campaign == battle and battle.save() == before, "restart is not committed yet")
	tap(app.deployment.tablet.get_node("Footer/Towers/Slots").get_child(0))
	check(not app.deployment.kit.towers.has("gun"), "restart allows new choices")
	await shot("stage-restart")
	key(KEY_ESCAPE)
	await frames(3)
	check(m.levels and not m.modal and battle.save() == before, "cancel deployment keeps saved battle")
	check(buttons[1].has_focus(), "return from new loadout focuses original card")
	check(highlighted() == [1], "one highlight after cancelling a restart")
	check(m.profile.read("campaign") == before and m.profile.latest == "dunes", "no write on cancel")
	await select_stage(1)
	if not choice("campaign"):
		return
	tap(resume)
	await frames(3)
	check(
		m.game == battle and m.paused and not m.in_menu and not app.deploying, "resume goes right to combat"
	)
	check(m.game.save() == before, "resume preserves the whole battle")
	await shot("stage-resumed")
	app.open_menu(true)
	await select_stage(1)
	if not choice("campaign"):
		return
	key(KEY_LEFT)
	key(KEY_ENTER)
	await frames(2)
	if not new_kit(1):
		return
	m.prefs.reduced = true
	app.apply_preferences()
	tap(app.deployment.tablet.get_node("Footer/Launch"))
	await frames(3)
	check(m.game != battle and m.game.wave == 0 and m.game.phase == "prep", "new battle committed at launch")
	check(m.profile.slots.campaign == m.game and m.profile.slots.dunes == dunes, "only replaces chosen stage")
	check(
		m.profile.read("manual") == pinned and m.profile.read("dunes") == other_stage, "no collateral writes"
	)
	check(m.profile.read("campaign") == m.game.save(), "new battle is saved")
	check(m.profile.cleared == 2, "restart keeps completed stages")
	app.open_menu(true)
	await other_player()
	await other_states()


func other_player():
	var first = m.profile
	var auto = first.read("campaign")
	var bookmark = first.read("manual")
	app.show_levels(false)
	var archive = app.dialogs.get_node("Archive")
	tap(app.title.get_node("Operations/Load"))
	await frames(14)
	tap(archive.cards[1])
	tap(archive.get_node("Details/Continue"))
	await frames(3)
	check(m.profile.number == 2 and m.levels, "switch to independent player")
	m.profile.grant("academy")
	app.refresh()
	await select_stage(1)
	if not new_kit(1):
		return
	key(KEY_ESCAPE)
	await frames(2)
	var second = Battle.new(518, "campaign")
	m.profile.save(second)
	app.refresh()
	await select_stage(1)
	if not choice("campaign"):
		return
	tap(resume)
	await frames(3)
	check(m.game == second and m.profile.number == 2, "only the active player's battle is restored")
	check(first.read("campaign") == auto and first.read("manual") == bookmark, "other player unaffected")
	app.open_menu(true)
	m.profile.grant("campaign")
	m.prefs.reduced = true
	app.apply_preferences()


func other_states():
	for j in D.STAGES.size():
		var mode = D.STAGES[j]
		m.profile.slots.erase(mode)
		app.refresh()
		await select_stage(j)
		if not new_kit(j):
			return
		key(KEY_ESCAPE)
		await frames(2)
		var previous = Battle.new(712, mode)
		m.profile.slots[mode] = previous
		for phase in ["victory", "defeat"]:
			previous.phase = phase
			app.refresh()
			await select_stage(j)
			if not new_kit(j):
				return
			key(KEY_ESCAPE)
			await frames(2)
			check(m.levels and m.profile.slots[mode] == previous, "keep " + phase + " until launch")
		if mode == "academy":
			previous.phase = "prep"
			previous.lesson = "complete"
			previous.guide_pending = "battle:5"
			app.refresh()
			await select_stage(j)
			if not new_kit(j):
				return
			key(KEY_ESCAPE)
			await frames(2)
			var tutorial = Battle.new(712, mode)
			m.profile.save(tutorial)
			app.refresh()
			await select_stage(j)
			if not choice(mode):
				return
			tap(resume)
			await frames(3)
			check(m.game == tutorial and m.course_prefs and not m.in_menu, "resume teaching " + mode)
			app.open_menu(true)
			await frames(2)
	m.profile.grant("dunes")
	var ongoing = Battle.new(444, "dunes")
	ongoing.endless = true
	m.profile.save(ongoing)
	app.refresh()
	root.gui_release_focus()
	key(KEY_ENTER)
	await frames(14)
	if not choice("dunes"):
		return
	key(KEY_ENTER)
	await frames(3)
	check(m.game == ongoing and not m.in_menu, "continue endless from recommended stage")
