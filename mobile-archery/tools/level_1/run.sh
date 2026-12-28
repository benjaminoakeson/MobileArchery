#!/bin/bash
# Builds and checks level 1. See documentation/environment_design.md.
tools="$(cd "$(dirname "$0")" && pwd)"
project="$(cd "$tools/../.." && pwd)"
output="$tools/output"
# How many Godots may run side by side.
jobs_at_once="${JOBS:-6}"

usage() {
	cat <<'TEXT'
run.sh ground             Make the ground maps and a picture of them. Doesn't change the project.
run.sh compare            Say where those maps differ from the terrain in the project.
run.sh import [force]     Write them into the terrain and bake the ground and the water.
run.sh check              All checks: lanes, hits, paths, and things inside each other.
run.sh speed              How long planting and the shot preview take.
run.sh planting save      Remember where all plants are...
run.sh planting compare   ...and say what a change did to them.
run.sh views spots        Pictures from all spots. Also `paths`, names of spots,
                          or from,x,z:to,x,z such as 27,4,10:46,5,0.
TEXT
}

# Godot without a window. Planted things have no positions here.
headless() {
	timeout 120 godot --headless --path "$project" -s "$tools/$1" -- "${@:2}" 2>&1
}

# Godot with real rendering, but still no window if gamescope is there.
rendered() {
	local game=(godot --path "$project" --resolution 540x960 -s "$tools/$1" -- "${@:2}")
	if command -v gamescope > /dev/null; then
		timeout 120 gamescope --backend headless -W 1080 -H 1920 -- "${game[@]}" 2>&1
	else
		timeout 120 "${game[@]}" 2>&1
	fi
}

# Starts a job in the background: name, then the command. Its output goes to output/<name>.log.
logs=()
start() {
	while (( $(jobs -rp | wc -l) >= jobs_at_once )); do wait -n; done
	logs+=("$output/$1.log")
	"${@:2}" > "$output/$1.log" &
}

# Waits for all jobs and shows their lines that start with "| " or FOUND. Succeeds only if all of them got to their end.
finish() {
	local failed=0
	wait
	for log in "${logs[@]}"; do
		if ! grep -q "^DONE" "$log" || grep -q "SCRIPT ERROR" "$log"; then
			echo "FAILED: $(basename "$log" .log) didn't finish properly, see $log"
			grep -m 3 -A 3 "SCRIPT ERROR\|Parse Error" "$log"
			failed=1
		fi
	done
	cat "${logs[@]}" | grep '^| ' | cut -c3-
	cat "${logs[@]}" | grep "^FOUND" | sort > "$output/found.txt"
	if [ -s "$output/found.txt" ]; then
		echo "Found, listed in $output/found.txt:"
		cut -d: -f1 "$output/found.txt" | sort | uniq -c | sed 's/FOUND //'
	fi
	return $failed
}

mkdir -p "$output"
[[ "$1" == check || "$1" == views || "$1" == import || "$1" == compare ]] && [ ! -f "$output/paths.json" ] && "$0" ground
case "$1" in
	ground)
		cd "$tools" && uv run --no-project --with numpy --with scipy --with pillow python ground.py ;;
	compare)
		start compare headless import_ground.gd; finish ;;
	import)
		start import headless import_ground.gd write "${@:2}"; finish ;;
	check)
		start paths headless check_paths.gd
		start lanes rendered check_lanes.gd
		start hits_rocks rendered check_hits.gd rocks
		start hits_wood rendered check_hits.gd wood
		for part in 0 1 2 3 4 5; do start "overlaps_$part" rendered check_overlaps.gd "$part/6"; done
		finish ;;
	speed)
		start speed rendered check_speed.gd; finish ;;
	planting)
		start planting headless planting.gd "$2"; finish ;;
	views)
		for part in 0 1 2 3; do start "views_$part" rendered views.gd "${@:2}" "$part/4"; done
		finish; echo "Pictures are in $output/views" ;;
	*)
		usage ;;
esac
