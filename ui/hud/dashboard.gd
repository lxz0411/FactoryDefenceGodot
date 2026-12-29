extends "res://ui/control_panel.gd"
signal navigate(point: Vector2)
const Industry := preload("res://sim/industry.gd")
const Guidance := preload("res://ui/hud/guidance.gd")
var cue := {}
var current
var previous_layout := []
var last_actions := []
var elapsed := 0.0
var last_chain := 0
var navigation_height := 74.0
@onready var inspector = $Inspector
@onready var arrival = $Arrival


func _ready():
	resized.connect(_relayout)


func _relayout():
	arrival.restore_layout()
	_arrange()
	if current:
		arrival.advance(0.0, current.prefs.reduced)


func _navigate(point: Vector2):
	navigate.emit(point)


func _arrange():
	if not current:
		return
	var m = current
	var portrait := size.x < 795
	var narrow := size.x < 1162 or size.aspect() < 0.95
	var small := size.x < 1210
	var short := size.y < 784
	var nav := 134 if portrait else 74
	$StatusBar.offset_bottom = nav
	# On narrow boards the boss bar occupies its own row above the HUD.
	var boss_row: bool = $Boss.visible and (size.x < 1260 or (short and inspector.visible))
	$Boss.arrange(size.x, nav + (0 if boss_row else 13), boss_row)
	if boss_row:
		nav += ceili($Boss.size.y)
	$Threat.position.y = nav + (12 if short or portrait else 23)
	$Threat.position.x = size.x - (294 if small else 307)
	$Dock.arrange(size, m.prefs.dockHidden, m.prefs.reduced)
	var bottom: float = $Dock.position.y
	var offset := 10 if short else 12
	var radar_scale := 0.76 if small or short else 1.0
	if narrow:
		radar_scale = 0.63 if portrait else 0.76
	$Radar.scale = Vector2.ONE * radar_scale
	$Radar.position = Vector2(
		14 if small else 27, bottom - 235 * radar_scale if narrow else size.y - 229 * radar_scale - 12
	)
	$Utilities.position = Vector2(
		size.x - (215 if small else 227), bottom - 144 if narrow else size.y - 133 - offset
	)
	$Utilities.scale = Vector2.ONE
	if small and not narrow:
		$Utilities.scale = Vector2.ONE * 0.88
		$Utilities.position.x += 25
		$Utilities.position.y += 14
	if $Dock.tall:
		$Radar.position.y = bottom - 194
		$Utilities.position = Vector2(size.x - 189, bottom - 166)
		$Utilities.scale = Vector2.ONE * 0.87
		$Utilities/Orbital.position = Vector2(0, -7)
		$Utilities/Orbital.scale = Vector2.ONE
		$Utilities/Lower.offset_top = -70
	else:
		$Utilities/Orbital.position = Vector2.ZERO
		$Utilities/Orbital.scale = Vector2.ONE
		$Utilities/Lower.offset_top = -55
	if narrow and m.game.free_training:
		# The centered radio sits over both ends of the dock in square and
		# portrait windows. Put the controls side by side below the radio.
		$Utilities.scale = Vector2.ONE * 0.76
		$Utilities.position = Vector2(size.x - 164, bottom - 140)
		$Utilities/Orbital.position = Vector2((12.0 - $Utilities.position.x) / $Utilities.scale.x, 63)
		$Utilities/Lower.offset_top = -70
	navigation_height = nav
	var narrow_strip: bool = size.x < 795 and not m.game.guided
	_arrange_strip($Tool, $Tool/Title, $Tool/Message, narrow_strip, 100, bottom)
	_arrange_strip($Pipe, $Pipe/Hint, $Pipe/Price, narrow_strip, 151, bottom)
	$Guide.arrange(size, m.prefs.dockHidden, bottom)
	$Paused.position = Vector2(
		(size.x - $Paused.size.x) * 0.5, nav + (171 if narrow else (100 if $Boss.visible else 13))
	)
	$Streak.position = Vector2(14 if small else 27, nav + (225 if portrait else 182))
	var tucked: bool = portrait and inspector.visible
	$Paused.get_node("Resume").visible = not tucked
	$Paused.size.x = 169 if tucked else 278
	if tucked:
		$Paused.position.x = 14
	else:
		$Paused.position.x = (size.x - $Paused.size.x) * 0.5
	inspector.arrange(size, bottom, nav)
	var opened = inspector.visible
	$Utilities.visible = not (
		(m.game.guided and $Dock.tall)
		or (opened and (inspector.choosing or m.game.teaching or short or narrow))
	)
	$Contacts.offset_right = -(14 if small else 27) - (inspector.box().size.x + 12 if opened else 0)
	$Contacts.offset_left = $Contacts.offset_right - (142 if portrait else 286)
	if opened and (short or narrow):
		$Threat.position.x = 14
		$Threat.scale = Vector2.ONE * clampf((size.x - inspector.box().size.x - 36) / 280.0, 0.48, 1)
	elif portrait and m.game.teaching:
		var fit = minf(1.0, (size.x * 0.5 - 56) / $Threat.size.x)
		$Threat.scale = Vector2.ONE * fit
		$Threat.position.x = size.x - $Threat.size.x * fit - 12
	else:
		$Threat.scale = Vector2.ONE
	$Contacts.position.y = (
		$Threat.position.y + (($Threat.size.y * $Threat.scale.y + 18) if $Threat.visible else 0)
	)
	if portrait and opened and not m.game.teaching:
		$Contacts.position.y = maxf($Contacts.position.y, $Streak.position.y + $Streak.size.y + 12)


# On phones, split the transaction summary across two lines in the space
# between the minimap and the view controls. The close icon remains clickable.
func _arrange_strip(panel: Control, title: Label, amount: Label, narrow: bool, split: int, bottom: float):
	var width := minf(324.0, size.x - 364.0) if narrow else 324.0
	panel.size = Vector2(width, 58 if narrow else 39)
	panel.position.x = (size.x - width) * 0.5 - (14 if narrow else 0)
	panel.position.y = bottom - (111 if narrow else (87 if $Dock.tall else 78))
	title.position = Vector2(6, 1 if narrow else 0)
	title.size = Vector2(width - 38 if narrow else split - 6, 28 if narrow else 39)
	amount.position = Vector2(6 if narrow else split, 27 if narrow else 0)
	amount.size = Vector2(width - 38 if narrow else width - split - 34, 29 if narrow else 39)
	panel.get_node("Close").position.y = (panel.size.y - 16) * .5


func _slide(delta: float):
	var last_y: float = $Dock.position.y
	if not $Dock.advance_slide(delta):
		return
	# Sliding only translates dependent controls. Avoid re-laying out the
	# cards or resetting the fitted radio text on every animation frame.
	var bottom: float = $Dock.position.y
	var shift := bottom - last_y
	if size.x < 1162 or $Dock.tall:
		$Radar.position.y += shift
		$Utilities.position.y += shift
	$Tool.position.y += shift
	$Pipe.position.y += shift
	$Guide.follow_dock(size, bottom)
	inspector.arrange(size, bottom, navigation_height)


func target_control(id: String):
	if id.begins_with("card-"):
		return $Dock.cards.get(id.trim_prefix("card-"))
	if id.begins_with("stock-"):
		return $StatusBar/Inventory.get_node(id.trim_prefix("stock-").capitalize())
	match id:
		"contacts":
			for button in $Contacts.get_children():
				if button.visible:
					return button
		"surface":
			return $Dock/Handle/Surface
		"dockToggle":
			return $Dock/Handle/Toggle
		"pauseNote":
			return $Paused
		"upgrade", "skillOptions":
			return inspector.target_control(id)
	return null


func occluded(point: Vector2):
	for element in [
		$StatusBar,
		$Dock/Tray,
		$Dock/Handle/Toggle,
		$Dock/Handle/Surface,
		$Guide/Radio,
		$Threat,
		$Paused,
		$Boss,
		$Utilities/Lower,
		$Utilities/Orbital,
		$Pipe,
		$Tool
	]:
		if element.is_visible_in_tree() and element.get_global_rect().has_point(point):
			return true
	return false


func _contacts(m):
	var pending = m.profile.pending(m.game) if not m.game.ended else []
	# Keep a single row clear of the radar. Reading a contact advances the queue.
	pending = pending.slice(0, 2 if size.x < 795 else 4)
	$Contacts.visible = true if pending and not m.modal and not m.underground else false
	for button in $Contacts.get_children():
		button.visible = button.get_meta("enemy") in pending


func _order(m):
	$Pipe.visible = m.underground
	if m.underground:
		var read := Read.pipe(m)
		$Pipe/Hint.text = read.hint
		$Pipe/Price.text = read.price
		var needed = m.preview.get("price", D.rules.pipePrice)
		price_ink($Pipe/Price, m.erasing or m.game.stock.metal >= needed, "ffca74")
		ink($Pipe/Hint, "ff8561" if read.invalid else "8eeaff")
	$Tool.visible = true if m.tool and not m.modal else false
	if $Tool.visible:
		$Tool/Title.text = (
			D.types[m.tool].name
			if m.tool in D.types
			else ("拆除模式" if m.tool == "sell" else D.data.weapons.pulse.name)
		)
		$Tool/Message.text = Read.order_cost(m)
		var enough := true
		if m.tool in D.types:
			enough = m.game.stock.metal >= D.types[m.tool].cost and not m.preview.get("shortage", false)
		elif m.tool == "pulse":
			var req = D.data.weapons.pulse
			enough = m.game.stock.ammo >= req.ammo and m.game.stock.power >= req.power
		price_ink($Tool/Message, enough, "c6dcee")


# Do not wait for the periodic counter refresh when an action becomes
# affordable or expires. Track thresholds, not every round fired in combat.
func _action_state(m) -> Array:
	var g = m.game
	var pulse = D.data.weapons.pulse
	var b = g.buildings.get(m.selected)
	var supplied := true
	if b:
		var unit = D.types[b.type]
		if b.type in D.towers:
			supplied = g.stock[unit.resource] >= D.shot_cost(b)
		elif unit.get("input"):
			supplied = Industry.has_input(g, b)
	return [
		g.revision,
		g.phase,
		m.speed,
		floori(g.stock.metal),
		g.matrices,
		g.stock.ammo >= pulse.ammo,
		g.stock.power >= pulse.power,
		g.strike_cd > 0,
		g.repair_cd > 0,
		g.hp < D.rules.coreHP,
		supplied
	]


func refresh(m, w, dt: float, force: bool):
	arrival.restore_layout()
	current = m
	elapsed += dt
	var g = m.game
	var actions := _action_state(m)
	if force or actions != last_actions or elapsed > 0.125:
		last_actions = actions
		elapsed = 0
		cue = Guidance.current(m)
		$StatusBar.refresh(m)
		$Threat.refresh(m)
		$Dock.refresh(m)
		$Utilities.refresh(m, w)
		$Radar.visible = not g.teaching
		$Paused.visible = m.paused and not m.modal and not g.ended
		$Boss.refresh(g)
		_contacts(m)
		inspector.refresh(m, w, force)
		var layout = [
			g.mode,
			g.guided,
			m.prefs.dockHidden,
			$Threat.visible,
			$Threat.size.y,
			$Boss.visible,
			$Paused.visible,
			inspector.visible,
			inspector.choosing
		]
		if layout != previous_layout or force:
			previous_layout = layout
			_arrange()
	_slide(dt)
	inspector.advance(m, dt)
	$StatusBar.advance_gains(g, dt)
	_order(m)
	$Boss.animate(dt, m.prefs.reduced)
	var chain: int = g.streak
	$Streak.visible = chain >= 6 and not m.underground and not g.teaching
	if $Streak.visible:
		$Streak/Count.text = str(chain)
		ink($Streak/Count, "ff7954" if chain >= 25 else "ffbb63")
		$Streak/Meter.scale.x = clampf(1 - (g.time - g.last_kill) / D.rules.chainTime, 0, 1)
		if not m.prefs.reduced and floori(chain / 10.0) > floori(last_chain / 10.0):
			$Streak/Count.pivot_offset = $Streak/Count.size * 0.5
			$Streak/Count.scale = Vector2.ONE * 1.3
		$Streak/Count.scale = $Streak/Count.scale.lerp(Vector2.ONE, minf(1, dt * 14))
	last_chain = chain
	if $Radar.visible:
		$Radar.refresh(m, w, dt)
	$Labels.refresh(m, w, cue, inspector.box() if inspector.visible else Rect2())
	$Guide.refresh(m, w, self, dt)
	arrival.advance(dt, m.prefs.reduced)
