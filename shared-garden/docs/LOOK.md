# The look of Shared Garden

One rule decides every picture: **a real garden, painted by hand, seen in soft afternoon light.**
The painted plants are where this comes from. Everything else is painted in the same hand: flat
fields of colour with a gentle brush texture, one soft light from the upper left, soft shadows,
and a little shine on the things that are good. Calm and adult. Premium, never loud.

The game itself stays simple: the same rules, the same bed, the same seven by seven squares. The
richness is in the pictures and the motion, never in more things to read.

## What it must never be

- **Cheap:** no glossy plastic, no neon, no thick black outlines, no bouncing cartoons, no rainbow
  gradients, no confetti storms, no pop-ups, no coins.
- **Overdone:** one effect per moment. If two things shine at once, one of them is wrong.
  Texture is felt, not seen: a person should notice the soil looks good, not that it is noisy.
- **Unreadable:** a full bed must read at a glance, also in grey, also on a 360 wide phone. Who
  planted what (dark and light pots), what grows, which plots are in shade and which plants would
  die must be clear before anything is pretty.

## The light

- One sun, upper left. Highlights sit on upper-left edges, shadows fall down and to the right.
- Shadows are soft and warm-dark (`#22160C` to `#3A2A1A`), never grey or black, never hard.
- Each season tints the light over the bed very lightly (`BedArt.SEASON_LIGHT`): spring fresh,
  summer golden, autumn amber, winter cool. It never changes what a plot means.
- Shine (`Shine`, `art/shine.gd`) is for good things only: a planting landing, points earned, a
  win, a star. Small, warm, quick, and it settles.

## The bed (board/board_view.gd)

- A raised wooden bed: oiled oak rail (`textures/bed.png`), dark worked soil between the plots,
  a soft shadow on the paper below.
- Each plot is a low raised square of worked soil, lit at its upper-left rim, with a soft shadow
  (`BedArt.draw_plot_shadow`). Four soil paintings rotate so neighbours never look stamped.
- Compost: darker soil with straw and curled dry leaves.
- Shade: a cool blue wash with brushed blue lines (the lessons call these "blue lines").
- Pond: painted water with a bank, ripples, and the lily pad.
- Pots: the glazed dark and light pots, with a soft contact shadow under each.
- Would wither: an amber ring round the pot and the amber "!" badge with a soft glow.
- The plot being chosen: a ring of warm light round the plot. A plot a lesson points to: a cream
  ring.

## Colour

Keep `art/palette.gd`. The paper stays warm (`PAPER`, `CARD`). The bed adds wood and soil:

| Use | Colour |
| --- | --- |
| Soil plot (lit / shadowed) | `#AC8963` / `#9A7752` |
| Soil between plots | `#553B27` |
| Rail (oak) | `#8F6239` |
| Compost | `#7D5B3B` |
| Shade wash and lines | `#3F55A6` |
| Soft shadow | `#22160C` |
| Warm light | `#FFDB73` (gold), `#FFF4D6` (cream) |

## Type

EB Garamond for titles, names and numbers; Inter for controls and small labels (`art/type.gd`).
Numbers that matter (scores) are large serif figures. Never more than three sizes on one screen.

## Cards, buttons and panels (art/ui_theme.gd)

- Cards: cream, rounded (12), a hairline edge and a very soft shadow below, as if lying on paper.
- The main button: deep blue enamel with a soft sheen at the top and a soft shadow. One per screen.
- Other buttons: cream cards with a hairline edge.
- Painted icons (`Icons`) on buttons and rows, in the same hand as the plants.

## Motion

- Everything answers a tap at once. Movement eases out, settles, and is over in under half a
  second, except the season turn (about three seconds, skippable) and a win.
- Planting: the pot drops, presses into the soil, a ring of soil and a small burst of light.
- Season turn: mint creeps, shade falls, plants that die droop and grey into compost, points rise
  as small gold figures to each gardener's score.
- Reduced motion (settings) turns every movement into a fade or a still, and every shine into a
  still glow. The game must be fully playable with it on.

## Making the pictures

- Vectors (plants, pots, icons, marks): `art/source/make_art.py`, then `preview.py`.
- Painted surfaces (soil, compost, shade, water, wood, shadows, glow):
  `art/source/make_textures.py` writes `art/textures/*.png`; `BedArt` draws them.
- `art/source/preview_bed.py out.png` paints a bed without the game, to try a look quickly.
- Screens: push a commit with `[screens]` in its message; the pictures arrive on the branch
  `screens/<your branch>` (`git fetch origin screens/<branch>` then `git archive FETCH_HEAD`).
