# Art

A printed field guide: a few flat inks on warm paper, bold shapes, shade as blue lines.

- `source/make_art.py` holds every drawing and writes `shapes.gd` and `../icon.svg`.
  Edit there, then run it and `source/preview.py <folder>` (needs `cairosvg` and Pillow).
- `plant_art.gd` (`PlantArt`) draws the pieces. `draw_plant(.., player)` picks inks for that pot;
  use player 1 on paper or a card. `plant_texture(plant, player, pixels)` gives a plant for a button.
- `ui_theme.gd` (`UiTheme`): set `theme_type_variation` to `Title`, `Heading`, `Caption`, `Note` or `Kicker`
  on a Label, `PrimaryButton` or `EntryButton` on a Button. `Panel` and `PanelContainer` are cards.
- `paper.gd` (`PaperBackground`): the paper behind every screen.
- `icons.gd` (`Icons`): the painted icons, drawn like the plants (`ICONS` in `make_art.py`).
  `Icons.on_button(button, "home", 22, on_dark)`, `Icons.sized(name, units)` for a texture,
  `Icons.draw(canvas, name, centre, radius)` from a `_draw()`. Spare ones for rewards and
  accounts: `star`, `laurel`, `ribbon`, `lock`, `seed`, `person`, `search`, `close`.
- `shine.gd` (`Shine`): light on good things, for any screen. `Shine.burst(host, at, radius)`,
  `Shine.rays(host, at, radius)`, `Shine.sweep(control)`, `Shine.petals(host)`, `Shine.ring(host, rect)`, `Shine.motes(host)`, and from a
  `_draw()` `Shine.glow(...)` and `Shine.spark(...)`. Reduced motion stills or skips them.
- `type.gd` (`Type`): the type scale. EB Garamond for titles, names and numbers, Inter for
  controls and small labels.
- `fonts/`: EB Garamond and Inter, SIL Open Font License (`fonts/OFL.txt`).

Each plant is told apart by shape: spiked disc (sunflower), toothed pairs of leaves (mint),
dome with a bee (hive), bloom on a stem (rose), curled frond (fern), low crinkled head (lettuce).
