class_name GameConfig
## Project-wide look settings. Flip one value here to ship a different style.
##
## skyline_mode: backdrop behind the rooftop (night) and docks (day) stages.
##   "kingston3d" = 3D Kingston waterfront buildings extruded from OpenStreetMap data, with a gradient sky (default)
##   "photo"      = the original photo-sky backdrop: the Poly Haven HDRI skies with real city photos, no 3D city
## For testing, the environment variable SKYLINE_MODE overrides this value without editing the file.
static var skyline_mode := "kingston3d"

static func skyline() -> String:
	var o := OS.get_environment("SKYLINE_MODE")
	return o if o in ["kingston3d", "photo"] else skyline_mode

static func use_kingston3d() -> bool:
	return skyline() == "kingston3d"
