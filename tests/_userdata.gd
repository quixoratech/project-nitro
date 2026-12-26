extends RefCounted
# Tests need a clean profile, but they run in the same user:// folder as the real game,
# so they used to delete whatever the developer had unlocked. Keep one copy the first
# time and reuse it, so nothing is lost permanently.

const SAVE := "user://save.json"
const BAK := "user://save.bak"
const TMP := "user://save.tmp"
const KEEP := "user://save.before-tests.json"

static func wipe() -> void:
	if FileAccess.file_exists(SAVE) and not FileAccess.file_exists(KEEP):
		DirAccess.copy_absolute(SAVE, KEEP)
		print("kept a copy of your profile at user://save.before-tests.json")
	for path in [SAVE, BAK, TMP]:
		DirAccess.remove_absolute(path)

# Screenshots go somewhere portable instead of /home/claude
static func shots() -> String:
	DirAccess.make_dir_recursive_absolute("user://shots")
	return "user://shots/"
