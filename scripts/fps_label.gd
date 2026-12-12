extends Label
## Smoke-test overlay: FPS dan draw calls, untuk cek awal di perangkat.


func _process(_delta: float) -> void:
	var fps := Engine.get_frames_per_second()
	var draws := RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	text = "FPS: %d | Draw calls: %d" % [fps, draws]
