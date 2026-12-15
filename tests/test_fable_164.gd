extends "res://tests/test_profiles.gd"

func test_two_logins_and_two_products() -> void:
	var stores := {}
	for account in ["a","b","b","a"]:
		for product in ["saves_demo","saves"]:
			var scope: String = account + "/" + product
			var root := SCRATCH.path_join(scope)
			var fresh := not stores.has(scope)
			if fresh:
				var api := FakeCloud.new()
				autofree(api)
				stores[scope] = api
				for prefix in ["","r_p1_","r_p2_","p2_"]:
					var src := root.path_join("source/slot_0.save")
					_save(src,{"saved_unix":20,"flags":{"owner":scope+prefix}})
					api.files[prefix+"slot_0.save"] = FileAccess.get_file_as_bytes(src)
			var cloud := SteamCloud.new(stores[scope])
			assert_eq(cloud.adopt_legacy(),int(fresh))
			for round_world in [false,true]:
				for slot in [1,2]:
					var dir := (root + ("_round" if round_world else "")).path_join("p%d"%slot)
					var prefix := SteamCloud.profile_prefix(slot,round_world)
					cloud.sync_dir(dir,prefix)
					var path := dir.path_join("slot_0.save")
					assert_eq(SteamCloud.cloud_name(path),prefix+"slot_0.save")
					assert_eq(SaveManager.read_dict(path).get("flags",{}).get("owner"),scope+("" if prefix=="p1_" else prefix))
	assert_eq(SteamCloud.cloud_name("user://saves_demo_round/p1/slot_0.save"),SteamCloud.cloud_name("user://saves_round/p1/slot_0.save"),"App namespace required")
