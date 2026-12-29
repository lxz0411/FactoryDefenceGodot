## Paired two-gun openings. Measure the actual return on two smelter
## upgrades with normal preparation, paid pipes and finite warehouses.
extends "res://tests/campaign.gd"


func check(ok, why):
	checks += 1
	if not ok:
		failures += 1
		push_error(why)


func line(g, inbound, outbound, kind):
	for cmd in [
		[0, "build", inbound[0], "mine"], [0, "build", outbound[0], kind],
		[0, "layPipe", inbound], [0, "layPipe", outbound]
	]:
		var issue = issue_order(g, cmd)
		check(issue.is_empty(), "%s %s %s" % [g.mode, cmd, issue])


func opening(desert: bool):
	var g = Battle.new(2137, "dunes") if desert else Battle.new(519, "campaign")
	if desert:
		line(g, [535, 572], [572, 609, 646], "foundry")
		line(g, [799, 798], [798, 797, 796, 759, 722], "ammo")
	else:
		line(g, [652, 651, 650, 613], [613, 612, 611, 648], "foundry")
		line(g, [717, 718, 755, 792], [792, 793, 794, 757, 720], "ammo")
	for site in [719, 644] if desert else [682, 607]:
		check(not g.build(site, "gun"), g.mode + " gun")
	return g


func expand_grid(g, desert: bool):
	if desert:
		line(g, [643, 680], [680, 681, 682, 683], "power")
	else:
		line(g, [835, 798, 761], [761, 760, 759, 722], "power")
	check(not g.build(756 if desert else 681, "arc"), g.mode + " arc")


func concentrate(g, i: int) -> int:
	# Spend the same wallet on just one tower, without advancing the clock.
	var copy = Battle.restore(g.save(false))
	if not copy:
		return 0
	for j in 9:
		if copy.upgrade(i):
			break
	return D.planned_level(copy.buildings[i])


func compare_opening(desert: bool):
	var base = opening(desert)
	var invested = opening(desert)
	if failures:
		return
	var site := 572 if desert else 613
	var furnace = invested.buildings[site]
	var first := []
	var paid := 0
	var highest := 0
	var recovered := 0.0
	var clipped := false
	for tick in roundi(240.0 / D.TICK):
		while D.planned_level(furnace) < 3:
			var before = invested.stock.metal
			if invested.upgrade(site):
				break
			paid += roundi(before - invested.stock.metal)
		for g in [base, invested]:
			g.step()
			g.drain()
			if g.stock.metal + g.transit.metal >= g.cap.metal - D.EPS:
				clipped = true
		if not first and invested.wave == 1 and invested.phase == "prep":
			first = [base.stock.metal, invested.stock.metal]
			highest = concentrate(invested, 644 if desert else 607)
			for g in [base, invested]:
				expand_grid(g, desert)
		if paid and invested.stock.metal >= base.stock.metal:
			recovered = invested.time
			break
	check(first.size() == 2 and first[0] > first[1], "investment should still cost money after wave one")
	check(paid == 100 and furnace.level == 3, "two fully paid smelter jobs")
	check(highest >= 6 and highest <= 8, "neither starved nor able to prepay level ten at wave one")
	check(not clipped and not base.gm and not invested.gm, "no capacity bias or grants")
	check(recovered >= 150 and recovered <= 210 and invested.wave == 2, "break-even around second wave")
	print(invested.mode, " W1 stocks ", first, " focused order L", highest,
		" recovered at ", snappedf(recovered, 0.1), "s in wave ", invested.wave)


func _init():
	for desert in [false, true]:
		compare_opening(desert)
	print("FAIL " if failures else "PASS ", checks, " opening checks, ", failures, " failures")
	quit(int(failures > 0))
