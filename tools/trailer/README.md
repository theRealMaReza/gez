# Website trailer

Remake it for each release:

1. Record the game footage in CI (about an hour):
   `gh workflow run ci.yml --ref main -f only=trailer`
   The "Record trailer footage" job puts one clip per shot on the
   `trailer-footage` branch. The shots are scripted in
   `godot/tools/record_trailer.gd`.
2. Build the trailer:
   `git clone --depth 1 -b trailer-footage https://github.com/theRealMaReza/gez footage`
   `python3 tools/trailer/assemble.py footage trailer.mp4`
   (ffmpeg and Pillow; captions and timings are in `PLAN` at the top).
3. Copy `trailer.mp4` and a frame as `trailer-thumb.webp` into the website
   repo's `assets/`.

`assets/` holds the five paintings (old captions cropped off) and the
choir-and-effects track; credits in `docs/CREDITS.md`.
