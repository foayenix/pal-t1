---
name: PAL website
description: A bright gym wall, black steel and one orange pin
colors:
  wall: "#f1f4f4"
  paint: "#a9c0ca"
  ink: "#13181a"
  steel: "#202427"
  pin: "#ff4a08"
  row: "#2f3539"
  quiet: "#46535a"
  quiet-on-paint: "#2f3b41"
  quiet-on-steel: "#b9c4c9"
  light: "#eef2f3"
  number: "#8a959b"
  white: "#ffffff"
  line: "#c5d0d5"
typography:
  display:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "min(15vw, 4.6rem)"
    fontWeight: 815
    lineHeight: 0.98
    letterSpacing: "-0.022em"
  headline:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "clamp(min(2.1rem, 10.5vw), 4.6vw, 4rem)"
    fontWeight: 815
    lineHeight: 1.03
    letterSpacing: "-0.012em"
  call:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "clamp(min(2.6rem, 13vw), 6.4vw, 5.75rem)"
    fontWeight: 815
    lineHeight: 1.03
    letterSpacing: "-0.022em"
  subhead:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "clamp(1.75rem, 3vw, 2.5rem)"
    fontWeight: 815
    lineHeight: 1.2
    letterSpacing: "-0.012em"
  title:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "1.375rem"
    fontWeight: 815
    lineHeight: 1.2
    letterSpacing: "-0.012em"
  lead:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "clamp(1.125rem, 1.4vw, 1.3125rem)"
    fontWeight: 430
    lineHeight: 1.45
  body:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "1.125rem"
    fontWeight: 430
    lineHeight: 1.5
  label:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "1.125rem"
    fontWeight: 650
    lineHeight: 1.5
  small:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "1rem"
    fontWeight: 430
    lineHeight: 1.5
rounded:
  choice: "6px"
  button: "0.5em"
  screen: "28px"
spacing:
  side: "clamp(20px, 5vw, 72px)"
  room: "clamp(56px, 8vw, 120px)"
components:
  button:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.wall}"
    rounded: "{rounded.button}"
    padding: "0.95em 1.4em"
  button-hover:
    backgroundColor: "#2c3539"
    textColor: "{colors.wall}"
  button-clear:
    textColor: "{colors.ink}"
    rounded: "{rounded.button}"
    padding: "0.95em 1.4em"
  choice:
    backgroundColor: "{colors.wall}"
    textColor: "{colors.ink}"
    rounded: "{rounded.choice}"
    height: "48px"
  choice-picked:
    backgroundColor: "{colors.steel}"
    textColor: "{colors.light}"
    rounded: "{rounded.choice}"
---

# Design System: PAL website

## Overview

**Creative North Star: "Where the pin goes"**

A weight machine asks one question: where does the pin go? PAL answers it. So the website is a weight stack, and its headline ends in the number on the plate that holds the pin. You can put in your own reps, and the pin moves to the plate that the app would choose.

Every part of the page has one real thing from a gym in it: the stack, four machines on a floor, a loaded bar for every training day, half a year of the same pin. It is a gym by day, with a white wall and blue paint on its lower part, not a night club with neon.

The app still has its own, older look: Barlow and a lighter orange. The website shows the app's real screens, so the two meet there until the app follows.

**Key characteristics:**

- One real thing per section, no icons and no cards.
- Steel is a rendered picture. Everything else is flat.
- Heavy, round letters, like the numbers on plates.
- One orange thing per section.

## Colors

White wall, blue paint, black steel, and one colour that calls.

### Primary

- **Pin** (#ff4a08): the pin, the frame around the machine you point at, and the whole section that looks for testers. Selected text too.

### Neutral

- **Wall** (#f1f4f4): the page, and the text on dark buttons.
- **Paint** (#a9c0ca): the lower part of the wall, and the sections that belong to the machines and to privacy.
- **Steel** (#202427): the half year, the footer and a picked choice. **Row** (#2f3539) is one plate in the half year.
- **Ink** (#13181a): text, buttons and focus rings.
- **Quiet**: small print. It has its own shade on each ground: #46535a on the wall (7.2:1), #2f3b41 on the paint (6.1:1), #b9c4c9 on the steel (8.8:1).
- **Light** (#eef2f3): text on steel.
- **Number** (#8a959b): the numbers on plates that the pin is not in, and the line between the dots. For large numbers only (4.1:1). **White** (#ffffff) is the number that the pin is in, and a choice under the mouse.
- **Line** (#c5d0d5): the lines between questions.

### Named Rules

**The Pin Rule.** Orange marks what PAL points at. Buttons are ink. If a section has two orange things and the app's own screens are not the reason, one of them is wrong.

**The Dark Text Rule.** Text on orange is ink (5.3:1). White on this orange is too weak.

## Typography

**Font:** Figtree, one variable file, on this server. The app's Barlow shows only inside the app's screens.

### Hierarchy

- **Display** (815, `min(15vw, 4.6rem)`): the headline on narrow screens. On wide screens it has the size of the numbers on the plates, 0.8 of a plate, so that the sentence can end in one.
- **Headline** (815, up to 4rem): one per section, a little smaller where half the width has to do. The call for testers may reach 5.75rem.
- **Subhead** (815, 1.75 to 2.5rem): machines, days, the answer.
- **Title** (1.375rem): headings in running text.
- **Lead** (430, up to 1.3125rem): the paragraph under the headline of the page, and the pointers.
- **Body** (430, 1.125rem, line height 1.5): lines of up to 34em, about 75 characters.
- **Label** (650): what a group of choices or a pointer says. In a list, 760 marks compound lifts.
- **Small** (430, 1rem): what is made up, and what a picture shows.

Numbers in columns and on plates are tabular.

## Layout

The page has three layouts: up to 599 px, up to 899 px, and wider. The limits are written in em (37.5em and 56.25em), so someone with large default text gets the layout for narrow screens. Every section keeps `side` to the edges and `room` above and below. A section starts with a headline and, on wide screens, one paragraph next to it on the same bottom line.

Around the weight stack everything is measured in `--p`, the height of one plate. The stack stays in view while the question scrolls past, on phones too. Machines and app screens slide sideways on narrow screens, with the next one looking in.

## Elevation & Depth

Boxes have no shadows and no bevels. Depth is only in the rendered pictures, with light from the upper left. A light app screen on the light wall gets an edge of one pixel instead of a shadow: `0 0 0 1px rgb(19 24 26 / 0.16)`.

## Shapes

Small corners on things you press: 6px for choices, half a letter for buttons. App screens have 28px, like the phone. Sections are full bands without corners.

## Components

### Weight stack

The signature. The number the pin is in is white, the others are grey. After an answer the pin comes out, goes to its plate, goes in, and the plates above lift once. With reduced motion it is simply there. Without the script the page shows one answer and hides the choices.

### Buttons

Ink with wall-coloured text, one per section. The second action next to it is clear, with a line of 2px. Under the mouse, ink gets a little lighter and a clear button gets a tint. A press makes both 2% smaller.

### Choices

Wall-coloured boxes on the paint, at least 48px high. The picked one is steel with light text. They are real radio buttons, so arrow keys work.

### Pointers

A line of 2px from the app's screen to a few words. On narrow screens the words become a list under the picture.

### Questions

Lines instead of boxes. The arrow turns when a question is open.

### Focus

A ring of 3px in ink, 3px away. Light on the footer.

## Do's and Don'ts

### Do:

- **Do** take answers, lifts and numbers from the app. The tests compare them.
- **Do** say what is made up: the person, the workout, the drawings in place of a person.
- **Do** make app screens large enough to read, 390px wide if there is room.
- **Do** render new steel with `tool/build_steel.py`, so that light and material stay the same.

### Don't:

- **Don't** use orange for a button, a link or decoration.
- **Don't** imitate steel with gradients, bevels or shadows. Use a picture or leave it flat.
- **Don't** put a small label above a headline.
- **Don't** claim what nobody has measured: users, ratings, results.
