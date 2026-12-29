## One dispatch path for keyboard bindings and authored interface signals.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Lesson := preload("res://sim/lesson.gd")
const Industry := preload("res://sim/industry.gd")
const Build := preload("res://sim/construction.gd")


static func execute(app, id: String):
	var m = app.model
	var o = app.orders
	var g = m.game
	var hud = app.hud
	var rig = app.world.rig
	var i = m.selected
	var key = id.get_slice("/", 1) if "/" in id else ""
	m.last_motion = Time.get_ticks_msec()
	if id in ["home", "overview", "topView", "pitch"]:
		if id != "topView":
			rig.interact()
		app.camera_adjusted = id != "home"
	match id.get_slice("/", 0):
		"levels":
			app.show_levels(true)
		"back":
			app.show_levels(false)
		"atlas":
			if key:
				if m.modal == "manual" and m.page == 3 and key in D.bugs:
					m.atlas = key
					app.dialogs.select_enemy(m)
			else:
				app.dialog("manual", 3)
		"exitDesktop":
			if m.in_menu and not m.modal:
				app._shutdown()
		"loadGame":
			app.open_archive()
		"saveGame":
			app.save_manual()
		"requestDeletePlayer":
			app.request_delete_player()
		"confirmDeletePlayer":
			app.finish_delete_player(true)
		"player", "manualSave":
			app.load_player(key.to_int(), id.begins_with("manualSave/"))
		"restartStage", "continueStage":
			app.resolve_stage(id == "continueStage")
		"newGame":
			m.restart_mode = g.mode
			if m.profile.allowed(m.restart_mode):
				app.dialog("new")
		"confirmNew":
			app.sortie(m.restart_mode, true)
		"returnLevels":
			app.open_menu(true)
		"returnTitle":
			app.open_menu(false)
		"guideFinish":
			if g.teaching and g.lesson == "review":
				Lesson.change(g, "complete")
				app.save_game()
				app.open_menu(true)
		"gmGrant":
			if m.prefs.gm and not m.in_menu and not m.modal and not g.ended:
				g.grant_supply()
				hud.notify("GM 已生效　·　资源补至 9999，升级立即完成")
				app.save_game()
		"settings":
			app.dialog("settings")
		"help":
			app.dialog("manual")
		"manual":
			app.dialog("manual", int(key))
		"sound", "paths":
			app.preference(id)
		"pauseGrid":
			app.preference("grid")
		"dockToggle":
			app.preference("dockHidden")
		"topView":
			rig.toggle_top(m.prefs.reduced)
		"pitch":
			var target := 0.56 if rig.pitch > 1.14 else (0.936 if rig.pitch < 0.76 else 1.362)
			rig.orbit(0, target - rig.pitch)
		"cinema", "viewBack":
			o.cancel()
			m.watch = not m.watch
		"watchPause", "pauseNote", "pause":
			m.paused = not m.paused
			app.accumulator = 0
		"watchSpeed", "speed":
			m.speed = m.speed % 3 + 1
		"home", "overview":
			if g.teaching:
				rig.pass_view()
			elif id == "home":
				rig.center()
			else:
				rig.overview()
		"surface":
			o.exit_deck()
		"pipeLayer", "connect":
			if m.underground:
				o.exit_deck()
			else:
				var site = g.buildings.get(i)
				o.enter_deck(i if site and D.types[site.type].group == 0 else null)
		"pipeBend":
			m.vertical = not m.vertical
		"pipeCancel":
			o.cancel_pipe()
		"pipeRemove":
			if not g.guided:
				m.erasing = not m.erasing
				m.vertical = false
				m.pipe_anchor = null
				m.drag = {}
		"startWave":
			o.activate_wave()
		"guideAdvance":
			if not g.teaching or g.lesson == "review" or not hud.cue.get("advance"):
				return
			if hud.cue.get("read_key"):
				m.acknowledge(hud.cue.read_key)
			elif g.lesson == "complete":
				app.open_menu(true)
				return
			elif m.paused and g.lesson in Lesson.READY:
				app.warn("请先继续游戏")
				return
			else:
				o.cancel()
				Lesson.advance(g)
			app.save_game()
		"coreAccess", "openCore", "reactorTag":
			if not g.guided:
				o.select(D.HOME)
		"stock", "foe":
			if not g.guided:
				var panel := "wave" if id == "foe" else "inventory"
				var opened: bool = m.panel == panel
				o.cancel()
				if not opened:
					m.panel = panel
		"escape":
			if m.modal:
				app.close_dialog()
			elif m.watch:
				o.cancel()
				m.watch = false
			elif m.underground:
				o.cancel_pipe()
			elif m.tool or m.panel or i != null:
				o.cancel()
			else:
				app.dialog("settings")
		"dismissEnemy", "dismissModal", "dismiss", "resume", "cancelNew":
			if m.modal:
				app.close_dialog()
			else:
				o.cancel()
		"tool":
			o.set_tool(key)
		"cache":
			if not m.tool and not m.underground:
				o.select_tile(int(key))
		"cargo":
			o.complete(Industry.set_cargo(g, i, key))
		"enemy":
			if m.profile.contacts.has(key):
				m.profile.contacts[key].read = true
				m.profile.save_progress()
			if key == "brute" and Lesson.needs_contact(g):
				m.acknowledge("battle:4")
				app.save_game()
			app.dialog("enemy", key)
		"choice":
			if D.choices(g.buildings.get(int(key))):
				o.select(int(key))
		"skill":
			if not g.guide_pending:
				o.complete(g.choose(i, key))
		"priority":
			o.complete(g.set_priority(i, key))
		"placeMine", "placeCharge":
			if i != null:
				o.placed(i, "mine" if id == "placeMine" else "charge")
		"upgrade":
			if i == D.HOME or g.buildings.has(i):
				o.complete(g.upgrade(i))
		"recycle":
			o.complete(g.sell(i), true)
		"switchB":
			g.toggle(i)
			app.save_game()
		"repair":
			o.complete(Build.repair(g))
		"activeTool":
			o.cancel()
		"retry":
			if g.checkpoint:
				var retry = Battle.restore(g.checkpoint)
				if retry:
					if retry.free_training:
						retry.checkpoint = retry.save(false)
					app.replace(retry)
					app.save_game()
					hud.notice("retry", {"wave": retry.wave + 1})
		"endless":
			g.continue_endless()
			app.dialog("")
			app.save_game()
		"fullscreen":
			app.fullscreen()
		_:
			push_warning("Unknown interface action: " + id)
