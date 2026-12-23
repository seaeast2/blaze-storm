extends Node

# F5 opens game.tscn. F6 opens the author's actual level, including unsorted IDs.
# The Studio player owns gameplay and input on both PC and Caanoo.
var player_pid := -1

func _ready() -> void:
	call_deferred("launch")

func launch() -> void:
	var scene := get_tree().current_scene
	if not scene or Engine.is_editor_hint():
		return
	var args := PackedStringArray()
	if scene.scene_file_path.begins_with("res://levels/"):
		args.append_array(["--stage", str(scene.stage_id)])
	elif scene.scene_file_path.begins_with("res://scenery/sector_"):
		var number := scene.scene_file_path.get_file().get_basename().trim_prefix("sector_")
		args.append_array(["--stage", number])
	elif scene.scene_file_path == "res://scenery.tscn":
		args.append_array(["--stage", "1"])
	elif scene.scene_file_path != "res://game.tscn":
		return
	var root := ProjectSettings.globalize_path("res://")
	await get_tree().process_frame
	var log := []
	var result := OS.execute("make", ["-C", root, "pc"], log, true)
	if result != 0:
		push_error("Blaze Storm build failed\n" + "\n".join(log))
		get_tree().quit(1)
		return
	# Use the same Mesa runtime as the Studio make targets.
	var studio := OS.get_environment("STUDIO")
	if studio.is_empty():
		studio = OS.get_environment("HOME").path_join("works/caanoo")
	var mesa := studio.path_join("build/mesa22/usr/lib/i386-linux-gnu")
	if FileAccess.file_exists(mesa.path_join("dri/swrast_dri.so")):
		OS.set_environment("LD_LIBRARY_PATH", mesa)
		OS.set_environment("LIBGL_DRIVERS_PATH", mesa.path_join("dri"))
		OS.set_environment("EGL_PLATFORM", "surfaceless")
	OS.set_environment("STUDIO_ES", "1")
	OS.set_environment("STUDIO_STATIC", "prefer")
	# Present the GLES frame without creating a competing SDL GL context.
	OS.set_environment("SDL_RENDER_DRIVER", "software")
	OS.set_environment("SDL_FRAMEBUFFER_ACCELERATION", "0")
	OS.set_environment("SDL12COMPAT_OPENGL_SCALING", "0")
	if not OS.has_environment("SDL12COMPAT_WINDOW_SCALING"):
		OS.set_environment("SDL12COMPAT_WINDOW_SCALING", "3")
	OS.set_environment("SDL12COMPAT_SCALE_METHOD", "nearest")
	player_pid = OS.create_process(root.path_join("build/blaze-storm"), args)
	if player_pid <= 0:
		push_error("Could not start the Studio PC player")
		get_tree().quit(1)
		return
	print("Blaze Storm PC ", args)
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_MINIMIZED

func _process(_delta: float) -> void:
	if player_pid > 0 and not OS.is_process_running(player_pid):
		player_pid = -1
		get_tree().quit()

func _exit_tree() -> void:
	if player_pid > 0 and OS.is_process_running(player_pid):
		OS.kill(player_pid)
