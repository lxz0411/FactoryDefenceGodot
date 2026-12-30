## Permanent substrate never changes. A separate layer supports construction
## and exposes swimmers. 0 means covered; positive entries are melt deadlines.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Hull := preload("res://sim/maintenance.gd")

# Tile centres within squared distance 10 form rows of 3/5/7/7/7/5/3.
# This is independent of weapon reach and shared with the placement shader.
const FREEZE_RADIUS_SQ := 10

# Last natural shelf cell in each row, north to south.
const COAST := [
	-17,
	-11,
	-7,
	-4,
	-3,
	-2,
	-1,
	0,
	0,
	1,
	1,
	2,
	2,
	2,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	4,
	4,
	4,
	4,
	4,
	5,
	5,
	6,
	6,
	7,
	8,
	9,
	11,
	13,
	16,
	20
]


static func ocean(i: int) -> bool:
	return D.xs[i] > COAST[D.zs[i] + D.DUNE_R]


static func footprint(g, center: int) -> Array:
	var cells := []
	var extent := floori(sqrt(FREEZE_RADIUS_SQ))
	for dz in range(-extent, extent + 1):
		var half := floori(sqrt(FREEZE_RADIUS_SQ - dz * dz))
		for dx in range(-half, half + 1):
			var i := D.cell(D.xs[center] + dx, D.zs[center] + dz)
			if i >= 0 and i < g.terrain.size() and g.terrain[i] == "water":
				cells.append(i)
	return cells


static func refresh(g):
	var layer := {}
	for b in g.guns:
		if b.type == "cryo" and D.standing(b):
			for i in footprint(g, b.i):
				layer[i] = 0.0
	g.melt_at = INF
	for i in g.ice:
		if layer.has(i):
			continue
		var until: float = g.ice[i] if g.ice[i] > 0 else g.time + D.rules.iceMelt
		layer[i] = until
		g.melt_at = minf(g.melt_at, until)
	if layer != g.ice:
		g.ice = layer
		g.ice_revision += 1


static func thaw(g):
	var parts := []
	var cells := []
	g.melt_at = INF
	for i in g.ice:
		var until: float = g.ice[i]
		if until <= 0:
			continue
		if until > g.time + D.EPS:
			g.melt_at = minf(g.melt_at, until)
			continue
		cells.append(i)
		var b = g.buildings.get(i)
		if b:
			if b.get("wall"):
				parts.append(b.wall)
			parts.append(b)
	for i in cells:
		g.ice.erase(i)
	g.ice_revision += 1
	g.publish("thaw", {"cells": cells})
	if parts:
		var vision := Hull.detach(g, parts, true, true)
		g.update_world(vision)
	else:
		g.revision += 1
