# Changelog

## 2.5 — Glow: your own colour, and the day at a glance

- Key colour has five presets: Lilac, Coral, Gold, Lime and Sky. The sixth
  dot, Yours, opens the colour picker and takes any colour. The glow, the
  corners and the boxes are worked out from it, and if it is too dark to
  read on the page, the words are lifted until they read. The widgets and
  the Lock Screen follow it.
- The class on now has a glowing dot that drips and floats like water;
  the next class's dot is white. The break or lunch on now counts down
  with "N min left". Every short break reads "Break · N min".
- On a day picked by hand, no dot is white: nothing on that day is next.
- The holiday countdown's number is hollow, cut out of its box so the
  glow behind shows through.
- Picking a day swaps the list at once, as a tab does; only the day chips
  move. A shorter day no longer slides the Next holiday box up from the
  bottom of the screen like a sheet.
- The Next box's countdown is short: "in 11h 1m".
- A long class name, room or teacher is never cut short with "…": it is
  set in a narrower cut of the same face (standard, then condensed, then
  compressed) until it fits.
- The day picker is one track: the five days in it, and the day shown a
  pill of your key color that slides along it. The Odd/Even box is as it was.
- The day's first class has its room, and under it the teacher in
  brackets: "(Benedikt Gottschlich)".
- "G: Weekly Alignment" is "Weekly Alignment" everywhere.
- The homework badge is off the timeline rows; hold a row for its
  homework. Its other menu item is now "Location".
- Settings › Day › Show breaks hides the short breaks; lunch stays. The
  round cup button at the end of the day picker does the same. While the
  breaks are shown its cup is a tilted sticker in the heat-map finish of
  Glow's first icons, with steam curling up off it and a rim running round
  the key color's whole ramp; while they are hidden it goes cold, grey and
  still.
- Short breaks are in bright red, each on a small branch curling off the
  timeline's line, as Glow's first timeline had them, with a tiny red dot
  on the line where the branch leaves it and no rule running on after the
  words.
- Hold the day track and slide along it: the pill follows the finger from
  day to day, with a tick at each. Holding the Odd box still lifts the row
  to move it.
- 1F's short wing in the 3D school is one room, the MYP Library, and
  台東服務社 meets there. Scout Club's room reads "1F", and the 3D school
  lights the west end of 1F's long wing for it.
- "Colour" is spelled "color" in the app.
- Pulling the page down past the top no longer floods the top with light.
- Touch ID signs you in to ManageBac on the Mac, as Face ID does on the
  iPhone: sign in once and the login is kept in the Mac's keychain, on
  that Mac alone, and the next sign-in is filled in and sent after one
  touch. "Forget" in the sign-in sheet drops it.

## 2.4 — Glow: the light is alive

- The glow behind the page is drawn on the graphics card. Each light is
  a few soft blobs that drift round each other and run together like oil
  drops, so its shape keeps slowly changing.
- It breathes, swelling and fading about every five and a half seconds.
  In the last five minutes before a class the breath quickens; while a
  class is on, the light shrinks as the class runs out.
- The top light follows the Next box on a spring: it trails a swipe,
  stretches the way it is flung, and wobbles still. A finger on the page
  makes it lean towards it and brighten a little.
- In the 3D school, your room's light breathes with the page. Its light
  pools flat on the roof round the room and falls on the walls below;
  nothing rises out of the school.
- With Reduce Motion on, all of it stays still, as before.

## 2.3 — Glow: the school at night

The 3D school (tap a class) now matches Glow; Pixel keeps the sunny model.
- The school is a grey model in the dark: every part one matte grey by how
  light its colour was, under a dim cool light, on the page's own dark.
- Your class's room is the one lit thing: it glows in your key colour and
  its light falls on the walls and roof round it. The red pin and the
  flashing yellow are gone.
- It no longer turns by itself. It glides in to the room once as it
  opens, then moves only when you drag, pinch or twist it.
- The header is the room in the page's wide heavy face, with a round glass
  close button; the compass is glass and white; the room chips are the
  day picker's, the picked one filled white.

## 2.2 — Glow: one lit thing, and light that follows the finger

- The glow behind the page moves with your swipe and never on its own.
  The top light hangs over the Next box and goes wherever the box goes, so
  as you scroll into the day it slides away with it.
- The bottom glow comes up at a third of the page's speed, so the page has
  depth.
- Pulling past the top (or the end) swells and brightens that end's glow;
  letting go settles it back.
- Only the Next box and its light are in the key colour now. The picked
  day is white, "Tomorrow", the dots, the line, the breaks, lunch, the box
  titles, rules and the holiday figure are white or grey.
- With Reduce Motion on, the glow stays where it rests.

## 2.1 — Glow (fork: Arstoienn/managebac-timetable)

The Glassmorphism look, redone and renamed **Glow**. The stored setting is
still `glassmorphism`, so a phone that had it picked keeps it.

### Main page layout
- The day comes first: Next, then the day picker, then the day's classes.
  The holiday countdown and homework moved below the day (the default box
  order is now Now, Days, Day, Holiday, Homework; a saved order is kept).
- The header is the day's name as a left-aligned title, with the date and
  the weather in a line under it and the gear on the right.
- The day picker is one week at a time: Mon–Fri, with an Odd/Even switch
  that turns the row to the same weekday in the other week.
- The day's classes sit on the page instead of in a box. Times run down
  the left; short breaks are a small "5 min" with a rule, and lunch (or
  any longer gap) is a bar of its own.
- The Next box says how long until the next class when it is not today
  ("in 14 h 50 min").
- The holiday box is smaller: a smaller figure and sentence, and dates
  beside the names (under them when a name is long).

### Look
- One key colour per page, with glow ramps that stay in that colour's
  family (lilac no longer glows green and gold).
- Boxes are solid panels; Liquid Glass is only on the floating controls.
- The Now/Next box is filled in the key; it is the loudest thing on the page.
- The art behind the page holds still. The falling school icons and the
  count-up of the holiday figure are gone; Reduce Motion is respected.
- Setup fills the screen to its edges, and its Next button is in the key.

### Fixes
- Changing the day no longer flickers: class names used to be drawn to one
  shared width, so each row kept the last day's width for a frame.
- Class names keep their size when a room line is under them, and a long
  name no longer pushes the time off the screen.
- Long holiday names wrap instead of being cut off.
