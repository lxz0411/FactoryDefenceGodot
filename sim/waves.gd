## Seeded schedule, independent of rendering rate and camera.
extends RefCounted
const D := preload("res://sim/catalog.gd")


static func plan(mode: String, seed_value: int, wave: int) -> Dictionary:
	var c := D.data
	if c.exercises.has(mode):
		return lesson(mode, mini(c.exercises[mode].size(), wave))
	var desert := mode == "dunes"
	var extra := maxi(0, wave - c.waves.size())
	var stage = c.waves[mini(wave, c.waves.size()) - 1]
	var n: int = stage.count
	if extra:
		n = mini(D.rules.endlessLimit, n + extra * D.rules.endlessCount)
	var sources: Array = D.nests[mode].filter(func(s): return wave >= s.start)
	var rng := D.Sequence.new(581 + wave * 93719)
	var queens = stage.queens
	var worms = stage.worms
	if extra:
		queens = mini(sources.size(), floori(wave / 5.0)) if wave % 5 == 0 else 0
		worms = mini(9, 1 + floori((wave - 3) / 2.0))
	var boss = c.stages[mode].boss if wave == c.waves.size() else null
	var slots := elite_slots(n, queens, worms if desert else 0, boss)
	var gate_index := floori(D.Sequence.new((seed_value & 0xffffffff) * 0x9e3779b1).next() * sources.size())
	var entries := []
	var mix := {}
	for k in n:
		var r := rng.next()
		var type = "crawler"
		if slots.has(k):
			type = slots[k]
		elif r < stage.swarm:
			type = "swarm"
		elif r < stage.swarm + stage.swift:
			type = "swift"
		elif r < stage.swarm + stage.swift + stage.brute:
			type = "brute"
		var source = sources[gate_index if type == boss else (k + wave - 1) % sources.size()].i
		var f := float(k) / n
		var surge := 0.016 if wave < 4 else 0.043
		var t = (f - surge * sin(f * 6.0 * PI)) * stage.span
		var offset := (rng.next() - 0.5) * 0.68
		var speed := 0.93 + rng.next() * 0.14
		entries.append(
			{
				"type": type,
				"source": source,
				"t": t,
				"offset": 0 if type == boss else offset,
				"v": 1 if type == boss or type == "worm" else speed
			}
		)
		mix[type] = mix.get(type, 0) + 1
	var hp = (stage.desert if desert else stage.basin) + extra * D.rules.endlessHP
	return {
		"wave": wave,
		"list": entries,
		"mix": mix,
		"sources": sources,
		"span": stage.span,
		"count": n,
		"hpFactor": hp
	}


static func elite_slots(count: int, queens: int, worms: int, boss) -> Dictionary:
	var first := floori(count * 0.46)
	var slots := {}
	if boss:
		slots[first] = boss
	for i in queens:
		if slots.size() < count:
			slots[(first + slots.size()) % count] = "queen"
	var packs := mini(worms, count - slots.size())
	if packs == 0:
		return slots
	var free := []
	for k in count:
		if not slots.has(k):
			free.append(k)
	var cursor := 0
	for j in packs:
		var target := floori(count * (0.16 + 0.75 * (j + 0.5) / packs))
		while cursor < free.size() - (packs - j) and free[cursor] < target:
			cursor += 1
		slots[free[cursor]] = "worm"
		cursor += 1
	return slots


static func lesson(mode, wave) -> Dictionary:
	var ex = D.data.exercises[mode][wave - 1]
	var sources = D.nests[mode].filter(func(s): return wave >= s.start)
	var gates := {}
	for nest in sources:
		gates[nest.code] = nest.i
	var entries := []
	var mix := {}
	for j in ex.groups:
		for pack in ex.packs:
			mix[pack.type] = mix.get(pack.type, 0) + pack.count
			for k in pack.count:
				var item = {
					"type": pack.type,
					"source": gates[pack.source],
					"t": j * ex.gap + pack.at + k * pack.interval,
					"v": 1,
					"offset": pack.offset + pack.spread * (k % 3 - 1)
				}
				var pos := entries.size()
				while pos > 0 and entries[pos - 1].t > item.t:
					pos -= 1
				entries.insert(pos, item)
	return {
		"wave": wave,
		"sources": sources,
		"list": entries,
		"count": entries.size(),
		"span": entries.back().t,
		"mix": mix,
		"hpFactor": ex.hpFactor
	}
