Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

[DevHooks] args: { "fresh": "1", "orbit": "1", "no-intro": "1", "autoplay": "1", "time-scale": "8", "quit-after": "60", "save-dir": "old_plant_3407" }
[loader] loading res://scenes/slice.tscn
[town] hub 0 start town: 22 blocks (types { 1: 17, 3: 1, 2: 3, 0: 1 }), 57 buildings up to 26 floors, 15 blocks left to the lake
[town] hub 0 outskirts (start): { "tiles": 23, "buildings": 148, "skipped_wet": 469, "skipped_slope": 0, "lots": 51, "tallest": 29, "footprints": 148 }
[sites] verdance hub 0 (start_yard): 0 junk cells under its buildings cleared
[tunes] 90 songs listed, 7 with a file, 83 waiting for one (skipped)
[tunes] context play
[hubframe] hub 0
[outposts] hub 0: 3 outposts hex152004@(-20,185) hex100362@(18,-181) hex152679@(176,-49) levels []
[eggs] hub 0: 12 eggs, 19 props placed
[orbit] verdance f=128 near ring: pieces=9180 parts=19 landmarks=0 mounds=0
[orbit] slice on the globe: R=1840m hexes=163842 around=11.6km hubs=10 (nearest hub mean 1706m, min 1594m) loaded=false built=21495ms planet=332ms grid=38ms settle=1258ms junk_fill=4191ms
[warmup] 469 materials across 2 viewports
[loader] ready in 22575 ms, longest frame 6515 ms (ending in stage build) (res://scenes/slice.tscn)
[onboard] checklist step 1 done at 0.0 min
[tunes] CD in the rubble: first:sunbaked at hex 99759 (still there)
[onboard] checklist step 2 done at 0.0 min
[card] 0.0 min  dump3  "Fill the trash bin 3 times"  cubes=0 earned=0  planet 0.0% hubs 1 hexes 0 plants 0 base 1 income 0/min robots 0
[onboard] checklist step 3 done at 0.1 min
[onboard] objective dump3 done at 0.3 min
[Autoplay]    0.3 min  goal {"id":"scoop_15","n":1}
[Autoplay]    0.3 min  goal {"id":"dump_1","n":2}
[card] 0.3 min  compartment  "Buy a bigger chest"  price { "cubes": 35.0 }  cubes=25 earned=25  planet 0.0% hubs 1 hexes 0 plants 0 base 1 income 88/min robots 0
[orbit-perf] process_ms avg=139.23 max=2416.45 physics_ms avg=50.84 junk=8890 (near 2412 far 6206) junk_ms=0 mounds=0 landmarks=0 draw_calls=0 prims=0 streamer={"apply_us_max":8641,"apply_us_sum":23845,"build_us_max":127217,"build_us_sum":1718309,"built":23,"chunk_tris":79546,"collide":2,"horizon_m":441.450438944569,"jobs":0,"lod0":7,"lod1":12,"lod2":0,"near":66,"pending":0,"shell_ms":260,"shell_tris":61440,"view_alt":2.99550728556346}
[Autoplay] first_upgrade_s at 38.7s
[Campaign] first_upgrade_s at 0.6 min
[onboard] checklist step 4 done at 0.6 min
[onboard] objective compartment done at 0.6 min
[Autoplay]    0.6 min  goal {"id":"upgrade_1","n":3}
[card] 0.7 min  baler  "Save up for the Baler"  price { "cubes": 80.0 }  cubes=10 earned=45  planet 0.0% hubs 1 hexes 0 plants 0 base 1 income 74/min robots 0
WARNING: [money] legacy currency 'seeds' is now 'cubes' (x0.0); update the caller
     at: push_warning (core/variant/variant_utility.cpp:1033)
     GDScript backtrace (most recent call first):
         [0] _warn (res://core/currencies.gd:98)
         [1] resolve (res://core/currencies.gd:89)
         [2] get_currency (res://autoload/GameState.gd:95)
         [3] _snapshot (res://tools/autoplay.gd:2261)
         [4] update (res://tools/autoplay.gd:321)
         [5] _physics_process (res://player/patch.gd:315)
[Autoplay]   0.9 min cubes=10 rate=0.86/s partscur=27 seeds=0 parts=0 hexes=0 lv=[0, 0, 0, 0, 0] robots={  } hub=1 task=clean goals=3 research= pos=(1303.0, 289.8, -1265.2) esc=0
[orbit-perf] process_ms avg=38.56 max=47.38 physics_ms avg=54.47 junk=8758 (near 2398 far 6582) junk_ms=0 mounds=0 landmarks=0 draw_calls=0 prims=0 streamer={"apply_us_max":8641,"apply_us_sum":24654,"build_us_max":166782,"build_us_sum":2035402,"built":25,"chunk_tris":79546,"collide":2,"horizon_m":441.842003122649,"jobs":1,"lod0":7,"lod1":12,"lod2":0,"near":65,"pending":1,"shell_ms":260,"shell_tris":61440,"view_alt":3.03809030829257}
[lumi] level 2 at 1.4 min (+23 cubes)
[orbit-perf] process_ms avg=36.09 max=49.97 physics_ms avg=51.25 junk=8588 (near 2751 far 5807) junk_ms=0 mounds=0 landmarks=0 draw_calls=0 prims=0 streamer={"apply_us_max":9512,"apply_us_sum":40682,"build_us_max":198438,"build_us_sum":2556755,"built":28,"chunk_tris":79546,"collide":2,"horizon_m":441.637769668984,"jobs":0,"lod0":7,"lod1":12,"lod2":0,"near":65,"pending":0,"shell_ms":260,"shell_tris":61440,"view_alt":3.01586944797214}
[Autoplay]   1.9 min cubes=61 rate=0.99/s partscur=37 seeds=0 parts=0 hexes=0 lv=[0, 0, 0, 0, 0] robots={  } hub=1 task=dump goals=3 research= pos=(1304.4, 290.5, -1263.5) esc=0
[Autoplay] baler_s at 144.1s
[Campaign] baler_s at 2.4 min
[onboard] objective baler done at 2.4 min
[Autoplay]    2.4 min  goal {"id":"baler_1","n":4}
[card] 2.4 min  power  "Sell 3 bales"  cubes=18 earned=133  planet 0.0% hubs 1 hexes 0 plants 0 base 1 income 53/min robots 0
[Autoplay] first_cube_s at 153.5s
[Campaign] first_cube_s at 2.6 min
[orbit-perf] process_ms avg=35.29 max=40.78 physics_ms avg=50.09 junk=8558 (near 2729 far 6073) junk_ms=0 mounds=0 landmarks=0 draw_calls=0 prims=0 streamer={"apply_us_max":10307,"apply_us_sum":67064,"build_us_max":198438,"build_us_sum":2987746,"built":31,"chunk_tris":79546,"collide":2,"horizon_m":441.380339999368,"jobs":0,"lod0":7,"lod1":12,"lod2":0,"near":65,"pending":0,"shell_ms":260,"shell_tris":61440,"view_alt":2.9878926240217}
[Autoplay] first_cashin_s at 159.8s
[Campaign] first_cashin_s at 2.7 min
[Autoplay]   2.9 min cubes=36 rate=0.95/s partscur=44 seeds=0 parts=0 hexes=0 lv=[0, 0, 0, 0, 0] robots={  } hub=1 task=clean goals=4 research= pos=(1305.8, 297.2, -1260.5) esc=0
[onboard] objective power done at 3.2 min
[Autoplay]    3.2 min  goal {"id":"bale_1","n":5}
[Autoplay]    3.2 min  goal {"id":"cash_1","n":6}
[card] 3.2 min  tower  "Build the signal tower"  price { "cubes": 50.0 }  cubes=75 earned=190  planet 0.0% hubs 1 hexes 0 plants 0 base 1 income 100/min robots 0
[Autoplay] lift_1_s at 191.6s
[Campaign] lift_1_s at 3.2 min
[orbit-perf] process_ms avg=39.13 max=45.92 physics_ms avg=48.63 junk=8499 (near 2915 far 5910) junk_ms=0 mounds=0 landmarks=0 draw_calls=0 prims=0 streamer={"apply_us_max":10307,"apply_us_sum":68223,"build_us_max":198438,"build_us_sum":3362903,"built":34,"chunk_tris":79546,"collide":2,"horizon_m":441.580591473153,"jobs":0,"lod0":7,"lod1":12,"lod2":0,"near":65,"pending":0,"shell_ms":260,"shell_tris":61440,"view_alt":3.00965239331299}
[orbit-perf] process_ms avg=35.94 max=47.17 physics_ms avg=39.58 junk=8475 (near 2867 far 6700) junk_ms=0 mounds=0 landmarks=0 draw_calls=0 prims=0 streamer={"apply_us_max":10307,"apply_us_sum":80869,"build_us_max":198438,"build_us_sum":3702163,"built":36,"chunk_tris":79546,"collide":2,"horizon_m":441.478079127514,"jobs":0,"lod0":7,"lod1":12,"lod2":0,"near":72,"pending":0,"shell_ms":260,"shell_tris":61440,"view_alt":2.99851048902656}
[Autoplay]   3.9 min cubes=42 rate=1.25/s partscur=55 seeds=0 parts=0 hexes=0 lv=[0, 0, 0, 0, 0] robots={  } hub=1 task=clean goals=6 research= pos=(1296.9, 285.8, -1272.4) esc=0
[DevHooks] quitting after 60.0s
[tunes] context none
[Autoplay] report: {"baler_s":144.1,"campaign_min":[["first_upgrade_s",0.6],["baler_s",2.4],["first_cube_s",2.6],["first_cashin_s",2.7],["lift_1_s",3.2]],"cubes":50.5019993278742,"cubes_fell":0,"cubes_made":7.0,"dead_gaps_min":[],"district":"Verdance","earned_total":215.501999327874,"fell_through":0,"first_cashin_s":159.8,"first_cube_s":153.5,"first_upgrade_s":38.7,"game_time_min":4.3,"game_time_s":257.4,"goal_gaps_min":[],"goals_done":6,"goals_total":81,"hexes_cleaned":0,"hub_level":1,"ignored_pieces":0,"junk_hexes":163811,"lift_1_s":191.6,"next_goals":["lift_1","hex_1","upgrades_5"],"pace_affordable_at_2nd_bale":0,"pace_cubes_at_2nd_bale":36.1565261138439,"pace_upgrades_at_2nd_bale":2,"parts_bought":0,"parts_found":3.0,"perfect_cubes":7.0,"remote_shops":0,"research_done":[],"research_idle_max_s":261.0,"research_idle_s":261.0,"research_starved_s":261.0,"robots":{},"stuck_escapes":0,"stuck_robots":{},"upgrades":{"baler":1,"compartment_size":1,"lift_strength":1}}
WARNING: 15 ObjectDB instances were leaked at exit (run with `--verbose` for details).
   at: cleanup (core/object/object.cpp:2536)
ERROR: 5 resources still in use at exit (run with --verbose for details).
   at: clear (core/io/resource.cpp:822)
ERROR: Pages in use exist at exit in PagedAllocator: N12VariantPools12BucketMediumE
   at: ~PagedAllocator (./core/templates/paged_allocator.h:170)
ERROR: 1 RID allocations of type 'PN13RendererDummy14TextureStorage12DummyTextureE' were leaked at exit.
