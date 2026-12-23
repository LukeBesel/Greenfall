extends GutTest
## systems/physics_guard.gd: Godot's physics step waits behind every task the workers have in their
## queue. The guard has to see such a queue, and see that it is gone.

const Guard := preload("res://systems/physics_guard.gd")


func test_a_queue_is_seen_and_its_end_too() -> void:
	var guard: Node = Guard.new()
	add_child_autofree(guard)
	guard._ask()
	OS.delay_msec(5)
	assert_false(guard.queue_is_long(), "free workers")
	var busy: Array[int] = []
	for i: int in OS.get_processor_count() * 2:
		busy.append(WorkerThreadPool.add_task(OS.delay_msec.bind(60), true))
	guard._ask()
	assert_true(guard.queue_is_long(), "every worker has something to do first")
	for id: int in busy:
		WorkerThreadPool.wait_for_task_completion(id)
	OS.delay_msec(5)
	assert_false(guard.queue_is_long(), "the queue is gone")


func test_physics_stands_still_only_while_there_is_a_queue() -> void:
	var guard: Node = Guard.new()
	add_child_autofree(guard)
	var body := RigidBody3D.new()
	add_child_autofree(body)
	await wait_physics_frames(3)
	var busy: Array[int] = []
	for i: int in OS.get_processor_count() * 2:
		busy.append(WorkerThreadPool.add_task(OS.delay_msec.bind(150), true))
	guard._ask()
	guard._before_step()
	var y: float = body.position.y
	await get_tree().physics_frame
	assert_eq(body.position.y, y, "the step was left out")
	assert_eq(guard.skipped, 1)
	for id: int in busy:
		WorkerThreadPool.wait_for_task_completion(id)
	OS.delay_msec(5)
	guard._before_step()
	await wait_physics_frames(5)
	assert_lt(body.position.y, y, "and it falls again")
