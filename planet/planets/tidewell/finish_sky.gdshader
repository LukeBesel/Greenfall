shader_type sky;
// [tw-finish] The finish set's backdrop: its sky over the water, the water itself under it.
#include "res://planet/planets/tidewell/finish_lib.gdshaderinc"

void sky() {
	if (under > 0.5) {
		COLOR = water_col(EYEDIR);
	} else {
		COLOR = sky_col(EYEDIR, 1.0);
	}
}
