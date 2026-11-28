# BeastXP

A single bar for your hunter pet's experience, for World of Warcraft: Forever. Nothing else.

The bar has no border: just a thin dark backing behind the fill, in the purple the game draws
experience in. It shows the pet's level, its experience into the level and the percentage, for
example `Level 14   340 / 2150  (15%)`. Hover it for the pet's name, the experience it still
needs, its experience per hour and the time to its next level, its loyalty rank (and whether it is
gaining or losing loyalty), its happiness and its unspent training points, unless you turn the
tooltip off. When the pet gains a level, the bar flashes, the game's level up sound plays and a line
in chat says how many training points it has to spend. When its happiness drops, a feed reminder,
once you turn it on, does the same in the new mood's color.

## Settings page

Type `/petxp`, pick *Settings...* in the bar's right-click menu, or open the game's *Options* and
look under *AddOns*. The page is laid out like the game's own settings, the same way ItemTree and
QuestForever lay out theirs:

- **Preview**: a copy of the bar, since the settings window usually covers the real one. It shows
  your pet when one is out and a sample pet otherwise.
- **Bar**: *Lock bar*, *Show tooltip*, *Width* and *Height*, *X position* and *Y position* (drag the
  slider, or type an exact number in the box beside it and press Enter), *Reset position*,
  *Texture*, *Color* (click the swatch for the color picker, or pick a preset), *Border* (*None*,
  *1 px*, *2 px* or *3 px*) and *Border color*. X and Y measure
  the bar's center from the center of the screen: X to the right, Y up, and below 0 the other way.
  The bar is kept whole on the screen.
- **Text**: the text style, *Text position* (*Inside*, *Above* or *Below* the bar), *Loyalty*,
  *Happiness* and *Training points*, *Font*, a *Font size* slider and *Outline*.
- **Tooltip and session**: *Experience rate* and *Reset session*.
- **Alerts and colors**: *Color by happiness*, *Preview mood* (shows the preview in each mood's
  color; the bar is not touched), *Level-up sound*, *Level-up flash*, *Level-up message*,
  *Level-up banner* and *Test alert*, which plays the alert on the bar and on the preview; then *Feed sound*, *Feed
  flash*, *Feed message* and *Test reminder* for the feed reminder.
- **Fade**: *Fade out of combat* and a *Faded opacity* slider.
- **Defaults** (top right) puts every setting back to how a fresh install has it, but leaves the bar
  where it is. It asks for a second click first.

When the settings window is too short for every row, the page scrolls under its title.

Every change shows on the bar at once. The page, the right-click menu and the slash commands all
change the same settings, so a change made in one shows in the others. In combat the game will not
open its settings window, so `/petxp` opens the page as soon as combat ends.

## Using it

The bar starts **unlocked** on a fresh install, so you can put it where you want straight away.

- **Move**: drag the bar.
- **Resize**: drag the grip in its bottom-right corner. It never grows wider than the screen.
- **Texture**: right-click the bar and pick from *Texture*. Blizzard, the character skills bar and a
  solid fill are always there, along with every status bar texture registered with LibSharedMedia.
- **Color**: right-click the bar and pick from *Bar color*: experience purple (the default), rested
  blue, reputation green, or *Custom color...* for the game's color picker. The bar previews the
  color as you drag, and Cancel puts the old one back. Tick *Color by happiness* in the same menu
  and the bar is green while the pet is happy, yellow while it is content and red while it is
  unhappy, and your own color again whenever the mood is unknown or no pet is out. It is off for a
  fresh install.
- **Border**: right-click the bar and pick *Border* for a solid `1 px`, `2 px` or `3 px` pixel
  border (off for a fresh install), and *Border → Color* for black, gray, white or *Custom color...*.
- **Text**: right-click the bar and pick how much it says under *Text*, or where it sits under
  *Text position* (*Inside* the bar, or centered *Above* or *Below* it). Each style entry shows an
  example:
  `Level 14   1290 / 2150  (60%)`, `14  1290/2150  60%`, `14  60%`, `60%`, or no text at all. The
  short style writes large numbers as `12.3k`. Tick *Loyalty*, *Happiness* or *Training points* in
  the same menu to add the pet's loyalty rank, its happiness (`Happy`, `Content` or `Unhappy`, as
  the game's pet panel words it) or its unspent training points after the text, for example
  `15%  Faithful  Happy  25 TP`. All three are off for a fresh install, and *No text* leaves them
  out too. Whatever the style, a bar shown with no pet out says `No pet`, and while the pet is dead
  the bar says `Pet dead`, keeping its experience in the fill.
- **Font**: right-click the bar for the font, the font size and the outline. The four fonts the game
  ships are always listed, along with every LibSharedMedia font.
- **Lock**: right-click the bar and tick *Lock bar*. A locked bar cannot be moved or resized, hides
  its grip, and hides itself while no pet is out. While it is unlocked it stays on screen even without
  a pet, so you can place it.
- **Tooltip**: right-click the bar and untick *Show tooltip*, and hovering over the bar or its grip
  shows nothing. It is on for a fresh install.
- **Experience rate**: the tooltip shows the pet's experience per hour and the time to its next
  level, worked out from this login. It counts only while the pet is out, so a dismissed pet does
  not drag the rate down, and it starts over for a different pet. Until a minute has passed with
  some experience gained, the tooltip says it is gathering. Untick *Experience rate in tooltip* to
  leave it out, or use *Reset session* on the settings page to start it over. It is left out at the
  level cap.
- **Level-up alert**: when the same pet goes up a level, the game's level up sound plays, the bar
  flashes white for a second, and chat says, in the same yellow as the game's line for your own
  level up, `Grimtooth has reached level 15!` and then `Grimtooth has 5 training points to spend.`
  The second line is left out when there are none. A banner near the top of the screen shows the
  same for a few seconds: the pet's name over *Level 15* in large gold letters between two gold
  lines, in the art of the game's level-up banner. Summoning, swapping or logging in never raises
  one. Turn each part off under *Level-up alert* in the right-click menu, which also has *Test
  alert*. All four are on for a fresh install.
- **Feed reminder**: when the pet's happiness drops, from Happy to Content or from Content to
  Unhappy, a short sound plays, the bar flashes in the new mood's color and a line in chat says, for
  example, `Grimtooth is now Content. Feed it to keep it Happy.` A summon, a swap, a login or a
  revival only notes the mood, and feeding it back up says nothing. Turn each part off under *Feed
  reminder* in the right-click menu, which also has *Test reminder*. All three are off for a fresh
  install, so tick the ones you want.
- **Fade**: tick *Fade out of combat* in the right-click menu and the bar fades to the faded opacity
  (40% for a fresh install, set on the settings page or with `/petxp fade <percent>`) while you are
  out of combat. It comes back to full in combat, under the mouse, while it is dragged or resized,
  while an alert flashes and in Edit Mode. It is off for a fresh install. The faded opacity and
  *Reset session* are on the settings page and in the slash commands, not in the right-click menu,
  like the width, height and position.
- **Edit Mode**: open the game's own *Edit Mode* (Esc menu) and the bar joins in: it shows even
  without a pet, lit up in Edit Mode's blue with its name and its X and Y above it, and can be
  dragged and resized even while locked. The X and Y follow the bar as you drag. Hover the bar and
  press the arrow keys to move it 1 at a time, or 10 with Shift; every other key, and the arrow keys
  anywhere else, work as usual, so Edit Mode's own arrow keys still move its frames. Closing Edit
  Mode puts the bar back as your settings have it, locked again if it was. An addon cannot become
  part of Edit Mode itself, so the bar does not snap to Edit Mode's grid and keeps its position in
  BeastXP's own settings.

The same options as slash commands, under `/beastxp` or `/petxp` for short. A texture or font is
found by its name or any part of it:

```
/petxp                    opens the settings page
/petxp help               lists these commands
/petxp lock | unlock
/petxp width <number>     from 80 to nearly the screen's width
/petxp height 6-64
/petxp position <x> <y>   from the center of the screen, for example: 0 -180
/petxp tooltip on | off
/petxp rate on | off      experience per hour and time to level in the tooltip
/petxp session            this session's rate; session reset starts it over
/petxp texture <name>     for example: blizzard, solid, skills
/petxp color              opens the color picker
/petxp color <color>      purple | blue | green | reset | a hex code like 33aaff
/petxp border <option>    on | off | 1-3 | color [black | gray | white | reset | hex]
/petxp happycolor on | off  green, yellow or red by the pet's happiness
/petxp levelalert sound | flash | chat | banner on | off   (alert works too)
/petxp levelalert test
/petxp feedalert sound | flash | chat on | off   (feed works too)
/petxp feedalert test
/petxp fade on | off      fade the bar while out of combat
/petxp fade 0-100         the faded opacity, in percent
/petxp text <style>       full | short | level | percent | none
/petxp textpos <pos>      inside | above | below (textposition works too)
/petxp loyalty on | off   the loyalty rank after the text
/petxp happiness on | off happy, content or unhappy after the text (happy works too)
/petxp training on | off  unspent training points after the text (tp works too)
/petxp font <name>        for example: friz, arial, morpheus
/petxp size 6-32
/petxp outline none | outline | thick
/petxp reset
```

On a character that is not a hunter the bar is never built and the addon stops listening after
login. The settings page is still there, since the settings are shared by every character.

## LibSharedMedia

BeastXP does not bundle LibSharedMedia-3.0. On its own it lists the textures and fonts the game ships.
For more, install any addon that registers media with LibSharedMedia, such as a SharedMedia pack or a
UI suite that brings its own, and its textures and fonts join the lists. BeastXP looks the library up
only when you open a list, so it finds it whichever addon loaded it.

A texture or font is saved by its file path, not its LibSharedMedia name, so a choice keeps working
however late the addon that registered it loads. If the file is gone (that addon was removed), the
bar falls back to the Blizzard texture or the Friz Quadrata font until you pick another.

## Install

Install it from CurseForge, or copy `BeastXP.toc`, `BeastXP.lua` and `BeastXP_Options.lua` into
`Interface\AddOns\BeastXP` in the Forever client folder, then restart the game. The game reads the
`.toc` only at startup, so a new addon, or a new file in one, is not picked up by `/reload`.

## Notes

- Forever only. The toc is `16001`; on any other client the addon prints one line and stays inert,
  leaving `BeastXPDB` untouched.
- Settings live in the account-wide `BeastXPDB`. The Forever beta writes a per-character
  SavedVariables file but never loads it back. Every setting applies immediately, with no reload.
- Event-driven: the bar refreshes on `UNIT_PET`, `UNIT_PET_EXPERIENCE`, `UNIT_LEVEL`,
  `PET_UI_UPDATE`, `PLAYER_XP_UPDATE` and `PLAYER_ENTERING_WORLD`, never from `OnUpdate`. The two
  exceptions are a drag in Edit Mode, where the X and Y follow the bar until it is let go, the
  one-second alert flash and the level-up banner, each only while it runs.
- `UNIT_HAPPINESS` and `UNIT_PET_TRAINING_POINTS` keep loyalty, happiness and training points
  current, on the bar and in an open tooltip.
- Each reading of the pet is compared with the last, so a summon or a swap is never taken for a
  level up, and the experience gained across a level boundary counts whichever the game reports
  first, the level or the experience. While a pet stays out, a swap is told by `UnitGUID("pet")`
  where the client gives one. The rate belongs to the pet's name, so a pet that comes back from a
  dismissal keeps it even if the client gives it a new GUID. Without a GUID, a pet the game says has
  changed is not compared with the last reading, so a swap to a pet with the same name raises no
  alert. The level up chat line waits half a second for the training points, and is left out if
  the pet is dismissed or swapped meanwhile.
- `UNIT_HEALTH` is asked for the pet alone where the client allows it, and read only to notice the
  pet dying or coming back; any other health change is ignored without a refresh. A dead pet the
  client no longer counts as out shows as `No pet`.
- `PLAYER_REGEN_DISABLED` and `PLAYER_REGEN_ENABLED` are registered only while *Fade out of combat*
  is on, and only fade the bar.
- A font file another addon ships loads in the background the first time the bar asks for it,
  usually when the pet first shows up after login. Until it is in, the bar's text uses Friz
  Quadrata; the game then switches to the file by itself but does not always draw the text again.
  So while the bar's text has not taken the chosen font, BeastXP looks again every quarter second,
  for up to ten seconds, and draws the text afresh once it has. That short check and the level up
  chat line are the only timers.
- The right-click menu's title and the settings page show the version from the toc, which the
  packager writes from the release tag.
- Loyalty, happiness and training points come from `C_PetInfo`, read the way the game's own pet
  panel and trainer read them. Whatever the client does not report is left out, on the bar and in
  the tooltip.

## Tests

`npm install` once, then `npm test`. It loads every file the `.toc` lists into a Lua VM on a mocked
WoW API (`tests/wow_stub.lua`) and runs `tests/spec.lua`. The mock includes a small stand-in for a
LibSharedMedia loaded by another addon. The mock is not the game, so still check the bar in the
client.

## Releasing

Add the release's notes to `CHANGELOG.md`, which becomes the file's changelog on CurseForge, then
push a tag such as `v1.1.0`. Neither the changelog nor this readme goes into the zip. The release
workflow (`.github/workflows/release.yml`) runs the tests, then the BigWigs packager builds the zip
from `.pkgmeta`, writes the tag into the toc's `Version`, and publishes it as a GitHub release and
to CurseForge under the Forever flavor. A tag containing `alpha` or `beta` is uploaded as that
release type. CurseForge needs the `CF_API_TOKEN` repository secret and the toc's
`X-Curse-Project-ID`; without them the packager only makes the GitHub release.
