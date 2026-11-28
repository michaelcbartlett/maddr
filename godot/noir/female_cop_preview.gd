extends "res://noir/base_cop_street.gd"
## Combat preview that always starts with the reviewed female officer.
func initial_cop_variant() -> String:return "female"
func _ready() -> void:
	super._ready()
	get_window().title="The Doctor — Female Cop Combat" if combat_enabled else "The Doctor — Female Cop Animation Preview"
	status.get_parent().get_child(0).text="THE DOCTOR / FEMALE COP COMBAT" if combat_enabled else "THE DOCTOR / FEMALE COP ANIMATION PREVIEW"
