# Planets AR

An augmented reality Solar System app for Android, made for the **CEN451 – Introduction to Mixed Reality Applications** course.

Point your phone at a table or the floor, pick a planet (or the whole Solar System), and place it in your room. Tap a planet to see facts about it.

![Saturn placed on a table](docs/images/saturn.png)

## Features

### Placing objects

- Detects horizontal surfaces (tables, floors) for placing, and vertical ones (walls) for occlusion
- Pick from a catalog with animated thumbnails: the Sun, all 8 planets, or the full Solar System
- A live preview follows a reticle in the middle of the screen. Tap **Place here**, or tap the exact spot you want
- The reticle's colour shows how good the spot is: cyan = detected surface, amber = estimated surface, white = mid-air
- Still works on shiny, glass, dark or plain surfaces: it extends a partly detected table, or places objects in mid-air, so placing never silently fails
- Dark or glossy floors (for example dark ceramic tiles): once any patch of the floor is detected, the whole floor is usable (up to 5 m from that patch)
- Surfaces stay usable while they are out of view (paused tracking)
- While placing, **− Size +** above the bar sets the size before dropping the object
- Detected surfaces are drawn as a subtle dot grid that brightens around the reticle
- Every object gets its own AR anchor, so it stays fixed in the room while you walk around
- Place up to 7 objects at once, including the same planet as many times as you like

### Interacting

- Tap an object to select it and open its info card
- Drag an object to move it; drag on empty space to rotate the selection
- Pinch with two fingers to resize, twist to rotate
- Or resize with the card's **Size** slider and − / + buttons (16 %–600 %)
- Objects close together or overlapping? Tap the same spot again to cycle through them
- The card has **Facts**, **Move**, **Copy** (places another one with the same size and rotation), **Reset** (original size and rotation) and **Delete**
- Inside a Solar System, the card's ‹ › arrows step through the Sun and planets without having to tap each one
- Tap empty space to deselect

### Planets

- Real NASA textures for every body
- Facts from the NASA planetary fact sheet (diameter, distance, day and year length, and more) with a short description
- Planets orbit at their real relative speeds (Earth year = 24 s at 1×), and Mercury really laps Neptune
- Real axial tilts, including the retrograde spin of Venus and Uranus
- Earth has a day/night terminator, city lights on the night side, moving clouds and a glowing atmosphere
- Earth comes with its Moon, which is tidally locked (always shows the same face)
- Saturn has its rings, and the Sun has a glowing halo
- Sizes and distances are compressed so the whole system fits on a table

### Realism

- **Occlusion:** detected real surfaces hide planets behind them (for example behind a wall, or under a table seen from below). Name labels behind a surface are hidden too, and hidden planets can't be tapped through it
  - Walls are usually detected only in patches, so each detected wall occludes 1.5 m beyond its patch
  - Limitation: only surfaces that ARCore/ARKit detected as planes occlude. Plain walls that were never detected, furniture and people don't, because PocketAR doesn't expose a depth map. Point the phone at a wall for a moment (posters, frames and texture help) so it gets detected
- **Shadows:** planets cast soft shadows onto the real surface under them, from an imaginary ceiling light

### Settings

- Toggle orbits & axes, name labels, occlusion, shadows, and always showing detected surfaces
- Time speed: ¼×, 1×, 4×, 16×. The speed chip on the bottom bar steps through them in one tap, next to pause/play
- **UI size:** Small, Normal, Large or Huge (remembered between runs)
- **Rescan room** restarts AR, **Remove all** clears every object
- Fold-out tips for surfaces that are hard to detect

### Look and layout

- Cosmic theme: deep-space panels with nebula glows and stars, violet → cyan gradient buttons, glowing planet thumbnails
- In landscape, sheets and the info card dock to the right so the object in the middle stays visible
- Long sheets scroll on short screens; facts are shown as compact tiles

### Status and help

- A hint bar at the top always tells you what to do next
- Clear messages for AR problems: device not supported, camera permission denied, Google Play Services for AR missing, too dark, moving too fast, or not enough texture
- A **Retry** button when AR setup or camera permission fails
- UI scales to the screen's density and respects notches / safe areas

## Built With

- [Godot 4.7](https://godotengine.org/)
- [PocketAR](addons/pocketar/) addon (ARCore / ARKit)

## How to Run

1. Open the project in Godot 4.7.
2. Press **Play** to try it on desktop (it uses a recorded table scene, the mouse acts as touch and the wheel resizes).
3. To run it on a phone, export to Android from **Project → Export**.

### Screenshot mode (desktop)

The app can set up a scene on its own and save a screenshot, using command-line user arguments:

```
godot -- --demo=<catalog|settings|placing|place|air|info|multi|under|under_off> [--view=Earth] [--shot=out.png] [--ui-scale=2] [--ui-size=0-3]
```

`under` pushes the placed object below the desk to check occlusion (it should be hidden). `under_off` shows the same scene with occlusion off. `--ui-size` previews a UI size without saving it.

## Documentation

A study guide explaining how the app works is in [docs/PlanetsAR_StudyGuide.pdf](docs/PlanetsAR_StudyGuide.pdf).

## Course

CEN451 – Introduction to Mixed Reality Applications
