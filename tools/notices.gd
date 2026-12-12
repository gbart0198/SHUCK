extends SceneTree
## Generate the license bundle using the same Godot installation as the export.

func _initialize() -> void:
	var f := FileAccess.open("res://build/windows/ThirdPartyNotices.txt", FileAccess.WRITE)
	if f == null:
		quit(1)
		return
	f.store_line("SHUCK uses Godot Engine (https://godotengine.org/)\n")
	f.store_line(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		f.store_line("\n" + str(component.name))
		for section in component.parts:
			f.store_line("\n".join(section.copyright))
			f.store_line(str(section.license))
	var licenses := Engine.get_license_info()
	for name in licenses:
		f.store_line("\n%s\n%s" % [name, licenses[name]])
	for family in ["LilitaOne", "Caveat", "DM-Sans"]:
		var license := FileAccess.get_file_as_string("res://fonts/%s-OFL.txt" % family)
		if license.is_empty():
			quit(1)
			return
		f.store_line("\n" + license)
	f.close()
	quit()
