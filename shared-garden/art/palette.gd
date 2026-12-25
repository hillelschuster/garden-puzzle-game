class_name Palette
## The field-guide inks: a few flat colours on warm paper. art/source/make_art.py uses the same ones.

const PAPER := Color8(242, 234, 215)
const CARD := Color8(250, 245, 232)
const LINE := Color8(214, 203, 178)      ## hairlines and card edges
const INK := Color8(31, 48, 41)
const MUTED := Color8(101, 101, 85)      ## secondary text; still readable on PAPER
const GREEN := Color8(44, 107, 73)
const LEAF := Color8(141, 179, 76)
const NIGHT := Color8(38, 52, 104)       ## player 0's pots
const DAY := Color8(250, 245, 232)       ## player 1's pots
const TERRA := Color8(196, 92, 52)
const ROSE := Color8(198, 47, 70)
const SUN := Color8(240, 173, 34)
const HONEY := Color8(226, 150, 46)
const WATER := Color8(67, 128, 143)
const SHADE := Color8(63, 83, 150)
const SOIL := Color8(229, 215, 182)
const COMPOST := Color8(211, 192, 153)
const WARNING := Color8(255, 208, 64)
const RULE := Color8(168, 154, 118)      ## printed rules: frames and dividers that must be seen
const SEASONS := [Color8(62, 122, 66), Color8(166, 104, 10), Color8(170, 74, 40), Color8(62, 84, 134)]


## The ink of a season (0 spring .. 3 winter): the bed frame and the season's name.
static func season_ink(season: int) -> Color:
	return SEASONS[clampi(season, 0, SEASONS.size() - 1)]
