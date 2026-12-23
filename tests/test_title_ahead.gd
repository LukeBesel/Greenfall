extends GutTest
## What the title makes ready while it waits for its scripts (ui/title_ahead.gd).


func _files() -> Array:
	return Economy.read_json(TitleAhead.FILES).get("files", [])


func test_every_file_is_there() -> void:
	assert_gt(_files().size(), 50)
	for entry: String in OrbitPreload.listed():
		assert_true(ResourceLoader.exists(TitleAhead.file_of(entry)), entry)


## A first launch is told apart before ShaderPreheat's script is there: the same folder, the same list.
func test_a_first_launch_is_what_the_preheat_says() -> void:
	assert_eq(TitleAhead.listed_shaders(), ShaderPreheat._listed("").size() + ShaderPreheat._listed("later_").size())
	assert_eq(TitleAhead.in_cache(), ShaderPreheat._cached())
	assert_eq(TitleAhead.no_shaders(), ShaderPreheat._is_first())


func test_an_entry_names_its_file() -> void:
	assert_eq(TitleAhead.file_of("tex:res://a/b.png"), "res://a/b.png")
	var model: String = AssetLib.MODEL_DIR % ["fern_02", "fern_02"]
	for entry: String in ["fern_02", "lite:fern_02@2500", "part:fern_02::leaf"]:
		assert_eq(TitleAhead.file_of(entry), model)


## The loading screen asks first, then the game's build: a file still on its way is collected once.
func test_a_file_asked_for_twice_is_collected_once() -> void:
	var path: String = _files()[0]
	OrbitPreload._paths = PackedStringArray([path])
	OrbitPreload._queue(path, false)
	OrbitPreload.start()
	assert_eq(OrbitPreload._paths, PackedStringArray([path]))
	OrbitPreload._paths.clear()


## Without a loading screen, or when every script is in, there is nothing to wait for.
func test_it_ends_with_the_wait() -> void:
	assert_true(Later.done())
	await TitleAhead.while_waiting("verdance")
	assert_eq(TitleAhead._held.size(), 0)
