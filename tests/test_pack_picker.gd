extends TestCase


func test_newest_version_wins() -> void:
	equal(versions(PackPicker.pick([pack("alex", 1), pack("alex", 3), pack("alex", 2)], 1)), {"alex": 3})


func test_stays_on_last_version_that_suits_an_older_engine() -> void:
	var online: Array[PackInfo] = [pack("alex", 1, 1), pack("alex", 2, 1), pack("alex", 3, 2), pack("alex", 4, 3)]
	equal(versions(PackPicker.pick(online, 1)), {"alex": 2}, "engine 1")
	equal(versions(PackPicker.pick(online, 2)), {"alex": 3}, "engine 2")
	equal(versions(PackPicker.pick(online, 3)), {"alex": 4}, "engine 3")


func test_a_pack_with_no_version_for_this_engine_is_left_out() -> void:
	equal(versions(PackPicker.pick([pack("cairo", 1), pack("moon", 1, 5)], 1)), {"cairo": 1})


func test_steps_down_when_a_needed_pack_is_too_old() -> void:
	# Cairo 2 asks for a newer engine, so Alexandria 2, which needs it, cannot be used either.
	var online: Array[PackInfo] = [
		pack("cairo", 1), pack("cairo", 2, 2), pack("alex", 1, 1, {"cairo": 1}), pack("alex", 2, 1, {"cairo": 2}),
	]
	equal(versions(PackPicker.pick(online, 1)), {"cairo": 1, "alex": 1}, "engine 1")
	equal(versions(PackPicker.pick(online, 2)), {"cairo": 2, "alex": 2}, "engine 2")


func test_steps_down_through_a_chain_of_needs() -> void:
	var online: Array[PackInfo] = [pack("a", 1, 1, {"b": 1}), pack("b", 1, 1, {"c": 1}), pack("d", 1)]
	equal(versions(PackPicker.pick(online, 1)), {"d": 1})


func test_same_version_is_taken_from_the_nearest_place() -> void:
	var copies: Array[PackInfo] = [pack("cairo", 1), pack("cairo", 1, 1, {}, "user://packs/cairo-1.zip"),
		pack("cairo", 1, 1, {}, "res://packs/cairo")]
	equal(PackPicker.pick(copies, 1).cairo.path, "res://packs/cairo")
	copies.pop_back()
	equal(PackPicker.pick(copies, 1).cairo.path, "user://packs/cairo-1.zip")


func test_order_puts_needed_packs_first() -> void:
	var picked := PackPicker.pick([pack("alex", 1, 1, {"cairo": 1}), pack("cairo", 1), pack("aswan", 1, 1, {"alex": 1})], 1)
	equal(PackPicker.in_order(picked).map(func(info: PackInfo) -> String: return info.id), ["cairo", "alex", "aswan"])


func test_packs_that_need_each_other_do_not_hang() -> void:
	var picked := PackPicker.pick([pack("a", 1, 1, {"b": 1}), pack("b", 1, 1, {"a": 1})], 1)
	equal(PackPicker.in_order(picked).size(), 2)
