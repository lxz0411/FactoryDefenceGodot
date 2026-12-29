## Scene coordinator. Does not create UI, cameras, buildings or materials.
## Animated instance buffers refer to meshes placed in the child scenes.
extends Node3D
const D := preload("res://sim/catalog.gd")
const Batches := preload("res://render/instances.gd")
const Surface := preload("res://render/surface.gd")
const Hull := preload("res://sim/maintenance.gd")
const HOLOGRAM := preload("res://render/materials/hologram.tres")

@onready var rig = $Camera
@onready var surface = Surface.new(self)
@onready var machinery = Batches.new($Machinery)
@onready var swarm = Batches.new($Swarm)
@onready var walls = Batches.new($Walls)
@onready var reactor = $Reactor
var current
var reduced := false
var revision := -1
var route_wave := -1
var routes := []
var t := 0.0
var yaws := {}
var pop := {}
var kick := {}
var medics := {}
var flights := []
var arc_contacts := {}
var ghost: Node3D
var below_revision := -1


func _ready():
	for part in reactor.get_children():
		if part.has_node("Silhouette"):
			part.get_node("Silhouette").show()
	for unit in $Placement.get_children():
		for part in unit.get_children():
			part.material_override = HOLOGRAM


func reset(g, prefs := {}):
	RenderingServer.global_shader_parameter_set("board_buffer", true)
	current = g
	revision = -1
	route_wave = -1
	below_revision = -1
	rig.radius = g.radius
	rig.field_bounds = g.field_bounds
	rig.reset_motion()
	reduced = prefs.get("reduced", false)
	$Atmosphere.reset(g, prefs)
	yaws.clear()
	pop.clear()
	kick.clear()
	medics.clear()
	flights.clear()
	$Effects.reset()
	if g.teaching:
		rig.pass_view()
	else:
		rig.center()
	refresh(g)


func quality(prefs):
	reduced = prefs.reduced
	$Atmosphere.quality(prefs)


func refresh(g):
	revision = g.revision
	g.arc_links.sync(g)
	surface.refresh(g)
	$Atmosphere.refresh(g)
	routes = g.routes()
	route_wave = g.plan.wave


func surface_at(point: Vector2):
	return surface.pick(point, rig, reactor, machinery, t)


func add_effects(events: Array):
	for e in events:
		match e.kind:
			"build":
				if e.type != "wall":
					pop[e.i] = 0.0
			"sell", "destroyed":
				if e.kind == "destroyed":
					$Effects/Breakup.burst(self, e)
				if e.get("support"):
					continue
				pop.erase(e.i)
				yaws.erase(e.i)
				kick.erase(e.i)
				medics.erase(e.i)
			"shot":
				if e.type == "quake":
					if not reduced:
						kick[e.i] = {"k": .164, "age": 0.}
				elif e.type != "arc":
					yaws[e.i] = atan2(e.tx - e.x, e.tz - e.z)
					if not reduced:
						kick[e.i] = {
							"k": 0.142 if e.type == "rail" else (0.078 if e.type == "gun" else 0.087),
							"age": 0.0
						}
		$Effects.add(e)


func animate_core(g):
	reactor.get_node("Plasma").position.y = 1.838 + sin(t * 2.13) * 0.036
	reactor.get_node("Plasma").rotation.y = t * 0.843
	reactor.get_node("Gyroscope").rotation.y = -t * 0.563
	for j in 2:
		var drone = reactor.get_node("Hauler" + str(j))
		var a := t * (0.469 if j else 0.398) + j * PI + 0.39
		var r := 2.36 + sin(a * 4) * 0.211
		drone.position = Vector3(sin(a) * r, 1.22 + j * 0.134 + 0.166 * cos(t * 1.71 + j), cos(a) * r)
		drone.rotation = Vector3(0.159, a + PI * 0.5, 0.171)
	var count: int = g.core_level - 1
	reactor.get_node("MatrixRail").visible = count > 0
	reactor.get_node("MatrixRail").rotation.y = t * 0.32
	for j in count:
		var a := t * 0.32 + TAU * j / count
		machinery.selectable(
			D.HOME, "matrixSocket", Vector3(0.85 * sin(a), 1.637, 0.85 * cos(a)), a, minf(1, 17.0 / count)
		)


func animate_sites(g, dt: float, real_delta: float):
	for site in surface.animated:
		var b = site.b
		var rigging = site.rig
		var k := 1.0
		if pop.has(b.i):
			pop[b.i] += real_delta * 5.3
			var v: float = pop[b.i]
			if v >= 1:
				pop.erase(b.i)
			elif not reduced:
				k += 0.195 * sin(v * PI) * (1 - v)
		var yaw := 0.0
		var pitch := 0.0
		var last: float = yaws.get(b.i, 0.0 if rigging.has("speed") else b.yaw)
		if rigging.has("speed"):
			if g.status(b) == "running" or (b.type == "beacon" and g.seen[b.i]):
				last += (
					rigging.speed
					* dt
					* (1 + 0.16 * b.level)
					* (1.0 if b.type == "beacon" else g.core_multiplier)
				)
			if rigging.get("axis") == "x":
				pitch = last
			else:
				yaw = last
		else:
			last = lerp_angle(last, b.yaw, 1 - exp(-dt * 19))
			yaw = last
		yaws[b.i] = last
		var offset := 0.0
		if kick.has(b.i):
			var recoil = kick[b.i]
			if b.type == "quake":
				# The piston hits the anvil on the simulation event, then
				# returns up the guide rails with a short damped rebound.
				var age: float = recoil.age
				offset = recoil.k * (1. - age) ** 2 * cos(age * 6.9)
				recoil.age += dt * 2.6
			else:
				offset = recoil.k * (1 - recoil.age) ** 2
				recoil.age += dt * 5.83
			if recoil.age >= 1:
				kick.erase(b.i)
		var growth: float = 1 + D.curve(b.level).steps * 0.0075 if b.type in D.towers else 1
		var p: Vector3 = site.mount
		p.y *= k
		if b.type == "quake":
			p.y -= offset
		else:
			p -= Vector3(sin(yaw), 0.302, cos(yaw)) * offset
		machinery.selectable(b.i, site.head, p, yaw, k * growth, pitch)
		for skill in b.get("skills", []):
			machinery.selectable(b.i, "mod-" + skill, p, yaw, k * growth, pitch)


func move_medics(g, dt: float):
	flights.clear()
	for station in g.stations:
		if not D.standing(station):
			continue
		if not medics.has(station.i):
			medics[station.i] = []
		var flight = medics[station.i]
		var orders = station.get("drones", [])
		for j in 3:
			var angle := j * TAU / 3
			var height := 0.473 + (0.474 if D.standing(station.get("wall")) else 0.0)
			var dock := D.pos(station.i, height) + Vector3(sin(angle), 0, cos(angle)) * 0.335
			if j >= flight.size():
				flight.append(dock)
			var f: Vector3 = flight[j]
			var dest = Hull.destination(g, orders[j] if j < orders.size() else null)
			var arrive = dest and dest.hp < dest.maxHp
			var orbit := angle + t * 0.72
			var p := (
				(
					D.pos(dest.i, 1.646 + 0.107 * cos(orbit * 3 + j * 2.6))
					+ Vector3(sin(orbit), 0, cos(orbit)) * 0.36
				)
				if arrive
				else dock
			)
			var left := Vector2(p.x - f.x, p.z - f.z).length()
			var progress := 1.0 if reduced else minf(1, dt * 9 / maxf(0.04, left))
			var altitude := lerpf(
				f.y, maxf(1.71, p.y) if left > 0.27 else p.y, 1.0 if reduced else 1 - exp(-dt * 13)
			)
			f = f.lerp(p, progress)
			f.y = altitude
			flight[j] = f
			if rig.on_screen(f.x, f.z, 1.5):
				machinery.add(
					"medic",
					f,
					orbit + PI if arrive else angle,
					1.1 if arrive else 0.79,
					minf(0.22, 0.24 * left)
				)
				if arrive and left < 0.52:
					flights.append({"p": f, "dest": dest})


func animate_swarm(g):
	swarm.begin()
	arc_contacts.clear()
	var linked: bool = not g.arc_links.pairs.is_empty()
	for e in g.enemies:
		if not g.visible(e) or not rig.on_screen(e.x, e.z, 3.0 if D.boss(e.type) else 1.5):
			continue
		var extent: float = D.bugs[e.type].size
		var diving: bool = g.submerged(e)
		var link = g.arc_links.contact_at(e.x, e.z) if linked and g.attackable(e) else null
		if link:
			arc_contacts[e.id] = link
		var slowed: bool = e.slow > 0 or link != null or e.has("chill")
		var gait: float = D.effects.frost.speed if slowed else 1.0
		var cycle: float = t * e.speed * gait * 14 + e.id * 7.831
		var stunned: bool = e.has("stun") or e.has("frozen") or e.has("iceLock")
		var stride := 0.0 if stunned else sin(cycle)
		var tint := Color.WHITE
		if e.hurt > 0:
			tint = Color(1.46, 1.14, 1.06) if D.boss(e.type) else Color(2.42, 2.13, 1.91)
		elif (not diving and e.has("frozen")) or e.has("shellHP"):
			tint = Color(.88, 1.61, 2.14)
		elif slowed and not diving:
			tint = Color(0.51, 1.43, 2.46)
		var p := Vector3(e.x, 0.022 + absf(stride) * 0.019, e.z)
		if diving:
			var swell := 0. if reduced else .019 * sin(t * 3.2 + e.id)
			p.y = -.102 - extent * (.302 if e.type == "leviathan" else (.446 if e.type == "siren" else .261)) + swell
		swarm.add("bug-" + e.type, p, e.yaw, extent, (0.064 if diving else 0.04) * stride, 0.04 * stride, tint)
		for signum in [-1, 1]:
			var f: float = stride * signum
			var lift := 0.0 if stunned else 0.038 * maxf(0, cos(cycle) * signum)
			p = Vector3(e.x + 0.058 * f * sin(e.yaw), 0.013 + lift, e.z + 0.058 * f * cos(e.yaw))
			if diving:
				p.y -= .11 + extent * .286
			swarm.add("leg" + str(signum) + e.type, p, e.yaw - (0.23 if diving else 0.117) * f, extent)
	if g.polar:
		for piece in surface.drift_ice:
			var p: Vector3 = piece.point
			if not rig.on_screen(p.x, p.z, 1.):
				continue
			var a: float = piece.angle
			var wave := 0. if reduced else t * 1.4
			p.y = -.082 + .017 * sin(a + wave)
			p.x += .039 * sin(a * 3. + wave * .55)
			p.z += .066 * cos(a + wave * .38)
			swarm.add(piece.key, p, a + .15 * sin(a + wave * .35), piece.scale, .073 * sin(wave + a))
	for b in g.guns:
		if D.has(b, "diamond") and not b.off and not b.get("upgrade"):
			var charge := clampf(1. - b.cd / D.fire_rate(b), 0., 1.)
			if charge > .02:
				swarm.add("ice-crystal", D.pos(b.i, 1.079), t * .72, charge)
	swarm.commit()


func hologram(g, ui):
	if ghost:
		ghost.visible = false
	var preview = ui.get("preview") if ui.get("preview") else {}
	var i = ui.get("hover")
	var tool = ui.get("tool")
	walls.begin()
	if preview.get("filled"):
		HOLOGRAM.set_shader_parameter("ghostTint", Vector3(0.063, 0.786, 0.969))
		for n in preview.filled:
			walls.add("wall", D.pos(n, 0.077))
	elif (
		tool in D.types
		and i != null
		and i >= 0
		and (not g.buildings.has(i) or preview.get("mounted"))
		and g.seen[i]
	):
		ghost = $Placement.get_node(tool)
		ghost.visible = true
		var rise := 0.09
		if preview.get("mounted") and D.standing(g.buildings.get(i)):
			rise = 0.51
		elif tool == "charge" and preview.get("clearing") == i and g.terrain[i] != "pool":
			rise = 1.14
		ghost.position = D.pos(i, rise)
		HOLOGRAM.set_shader_parameter(
			"ghostTint", Vector3(0.969, 0.159, 0.098) if preview.get("error") else Vector3(0.057, 0.877, 0.98)
		)
	walls.commit()


func render(g, dt: float, ui: Dictionary):
	if g != current:
		reset(g)
	if revision != g.revision:
		refresh(g)
	if route_wave != g.plan.wave:
		route_wave = g.plan.wave
		routes = g.routes()
	t += dt
	machinery.begin()
	animate_core(g)
	animate_sites(g, dt, ui.get("ui_delta", dt))
	move_medics(g, dt)
	machinery.commit()
	animate_swarm(g)
	hologram(g, ui)
	$Atmosphere.render(rig, g, t, ui)
	if ui.get("underground"):
		if below_revision != revision:
			below_revision = revision
			$Subsurface/Conduits.refresh(g)
		$Subsurface/Conduits.animate(g, ui, 0.0 if reduced else t, reduced)
	$Effects.render(self, g, dt, ui)
