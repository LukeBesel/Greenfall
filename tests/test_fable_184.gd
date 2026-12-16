extends "res://tests/test_pace.gd"

func test_nine_slot_mix() -> void:
	for level in [1,2,3,4]:
		var cap := Fleet.crew_cap_at(level)
		var best := 0
		var high := -1.0
		for cleaners in range(1,9):
			if maxi(cleaners,9-cleaners)>cap: continue
			var workers := []
			var units := 0.0
			var idle := 0
			var first_cash := 0
			for minute in 60:
				if minute>0 and minute<=9:
					var rid := "scoopie" if minute==1 or (minute>=3 and minute<=cleaners+1) else "haulbug"
					workers.append({"type":rid,"tier":0})
				var slice := CrewRate.fleet_work(workers,SphereFleet.ASSEMBLY_SECONDS)
				units+=float(slice.units)
				if float(slice.cubes)==0: idle+=1
				elif first_cash==0: first_cash=minute
			if units>high:
				best=cleaners
				high=units
			print("F184 cap=",cap," cleaners=",cleaners," units=",units," no-sale min=",idle)
			assert_eq(first_cash,2)
		assert_eq(best,mini(8,cap) if cap>=5 else 0)
