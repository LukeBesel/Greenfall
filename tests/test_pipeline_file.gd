extends GutTest
## systems/pipeline_file.gd: the Vulkan pipeline file is only written, and only trusted, whole.

const FILE: String = "user://pipeline_file_test.cache"


func after_each() -> void:
	DirAccess.remove_absolute(FILE)


func _put(says: int, holds: int) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_32(869)
	f.store_32(says)
	f.store_buffer(PackedByteArray())
	while f.get_position() < PipelineFile.HEADER + holds:
		f.store_8(1)
	f.close()


func test_a_file_is_whole_when_it_holds_what_its_header_says() -> void:
	_put(100, 100)
	assert_true(PipelineFile.whole(FILE))
	_put(0, 100)
	assert_false(PipelineFile.whole(FILE), "saved while pipelines were compiling")
	_put(100, 60)
	assert_false(PipelineFile.whole(FILE), "cut short")
	assert_false(PipelineFile.whole(""))


func test_the_workers_meet_only_when_none_is_busy() -> void:
	var met: Array[bool] = [false]
	WorkerThreadPool.wait_for_group_task_completion(PipelineFile.meet(3000, met))
	assert_true(met[0])
	var busy: int = WorkerThreadPool.add_task(func() -> void: OS.delay_msec(600))
	OS.delay_msec(30)
	met = [false]
	WorkerThreadPool.wait_for_group_task_completion(PipelineFile.meet(100, met))
	assert_false(met[0], "one is still compiling")
	WorkerThreadPool.wait_for_task_completion(busy)


func test_other_drivers_have_no_such_file() -> void:
	assert_false(PipelineFile.needed())
