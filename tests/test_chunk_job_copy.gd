extends GutTest
## Ground pieces are built on a worker thread. They must read their own copy of the cells: packed
## arrays are handed over by reference, so the game wrote into what the worker was reading.


func test_a_ground_job_keeps_its_own_cells() -> void:
	var src: String = FileAccess.get_file_as_string("res://planet/sphere/sphere_streamer.gd")
	assert_true(src.contains("job.state = cells.state.duplicate()"), "the job gets a copy")
	var live := PackedByteArray([1, 2, 3])
	var job := SphereChunkJob.new()
	job.state = live.duplicate()
	live[0] = 9
	live.resize(1)
	assert_eq(job.state, PackedByteArray([1, 2, 3]), "later writes and a new size do not reach the job")
