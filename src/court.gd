extends RefCounted
## Court geometry in one place. `K` scales the playing area horizontally (the original numbers are
## a regulation singles court); heights and the net stay put so shot arcs keep their shape.
const K := 1.2

const HALF_W := 2.59 * K        # singles side line
const HALF_L := 6.7 * K         # baseline
const SHORT := 1.98 * K         # short service line
const POST_X := 3.05 * K        # net post (doubles line)
const NET_H := 1.55
const NET_LEN := 6.1 * K
const SERVE_Z := 3.4 * K        # where the server stands
const LANE := 1.3 * K           # server / receiver offset from the centre line
const MARGIN := 0.3             # targets are kept this far inside the lines (smart aim)

## Playable area for a rally (a little outside the lines, like real footwork).
static func rally_bounds() -> Rect2:
	return Rect2(-3.5 * K, 0.45, 7.0 * K, HALF_L + 1.1 - 0.45)

static func clamp_in(x: float) -> float:
	return clampf(x, -(HALF_W - MARGIN), HALF_W - MARGIN)
