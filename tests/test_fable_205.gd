extends GutTest

func test_route_attention() -> void:
	var speed := SphereMotor.new().speed
	var schedule := WorldEvents.sched()
	for stage in [0,1,2]:
		var flags := {"has_baler":stage>=1,"has_signal_finder":stage==2}
		var allowed := WorldEvents.eligible_ids({"flags":flags,"robots":stage*5,"parts_left":30,"junk_hexes":200,"planted":stage*100,"max_hex_level":stage*2})
		for retire in [false,true]:
			var total := 0
			var rare := 0
			var random := RandomNumberGenerator.new()
			for seed_id in 32:
				random.seed = 20500+seed_id
				var t := float(schedule.get("first_after_s",210))
				var next := 0.0
				var recent := []
				while t*speed < 10000:
					var pool := allowed.duplicate()
					if retire or t<next: pool.erase("rare_part_signal")
					var pick := WorldEvents.pick_event(WorldEvents.defs(),pool,recent,random.randf(),int(schedule.get("no_repeat",2)))
					if pick=="": break
					if pick=="rare_part_signal":
						rare+=1
						next=t+1500
					total+=1
					recent.append(pick)
					t+=WorldEvents.next_delay(random.randf(),schedule)
			print("F205 stage=",stage," retired=",retire," events/km=",total/320.0," rare/km=",rare/320.0)
			if retire or stage<2: assert_eq(rare,0)
			else: assert_gt(rare,0)
