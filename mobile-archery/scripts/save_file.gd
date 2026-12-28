class_name SaveFile
## Reads and writes single values that are kept on the device.


## Returns the fallback if nothing was saved yet. A file that can't be read, or holds another type than
## the fallback, is kept as a copy.
static func read(path: String, section: String, key: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		return fallback
	var file := ConfigFile.new()
	var error := file.load(path)
	var saved: Variant = file.get_value(section, key, null) if error == OK else null
	if typeof(saved) == typeof(fallback):
		return saved
	push_error("Can't read %s. Starting over and keeping a copy of the file." % path)
	DirAccess.copy_absolute(path, path + ".broken")
	return fallback


static func write(path: String, section: String, key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.set_value(section, key, value)
	# Written next to the old file first, so being closed halfway never damages the save.
	var new_path := path + ".new"
	var error := file.save(new_path)
	if error == OK:
		error = DirAccess.rename_absolute(new_path, path)
	if error != OK:
		push_error("Can't save to %s: %s" % [path, error_string(error)])
