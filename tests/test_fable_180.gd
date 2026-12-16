extends "res://tests/test_zones_clear.gd"

func test_boundary_chatter() -> void:
	for hold in [0,3,6,12]:
		var crew := _crew(1)
		var bot := crew.spawn("scoopie",1,100,100,"worker","clean")
		var ring := _g.neighbors(100)
		for c in ring:
			crew.cells.state[c]=0
			crew.cells.junk[c]=120.0
		crew.cells.refresh_all()
		var last := -100
		var churn := 0
		for frame in 60:
			var direct := frame==31
			if not direct and frame-last<hold: continue
			var prior := int(bot.job)
			var cell: int = ring[2] if direct else ring[frame%2]
			crew.order(bot,cell)
			if direct: assert_eq(bot.job,cell)
			if bot.job!=prior:
				churn+=1
				last=frame
		print("F180 hold=",hold," jobs=",churn)
		assert_gt(churn,1)
		if hold==0: assert_eq(churn,60)
		else: assert_lt(churn,30)
