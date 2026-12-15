# Godot can still write a screenshot after losing whole groups of uniforms.
# Report the first cause even if it has scrolled past hundreds of draw calls.
/SCRIPT ERROR:|SHADER ERROR:|ERROR: Too many instances using shader instance variables|ERROR: Condition "global_shader_uniforms.instance_buffer_pos/ {
	if (!failures++) print $0 > "/dev/stderr"
}
END {
	if (failures) {
		print "Render check failed with " failures " errors in " FILENAME > "/dev/stderr"
		exit 1
	}
}
