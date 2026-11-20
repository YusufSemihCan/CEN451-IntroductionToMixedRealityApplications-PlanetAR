# Planets AR
Yusuf Semih Can 2022555475

An augmented reality Solar System app for Android, made for the **CEN451 – Introduction to Mixed Reality Applications** course.

Point your phone at a table or the floor, pick a planet (or the whole Solar System), and place it in your room. Tap a planet to see facts about it.

**Yunus hocaya not: Apartmanımdaki ani voltaj yükselmesi nedeniyle son güncelleme corruptlandı, bu sebeple gece yarısı bozulan kısmı tekrardan yapıyorum.

Telefona yüklemek için build dosyasındaki APK'yı kullanabilirsiniz.

Ayrıca ne kadar denesem de oklüzyonu godot'ta yapmayı beceremedim o yüzden şimdiye kadar bulduğum en iyi yöntemi ayarlarda seçenek olarak bırakıyorum.**

![Saturn placed on a table](docs/images/saturn.png)

## Features

### Placing objects

- Detects horizontal surfaces (tables, floors) for placing, and vertical ones (walls) for occlusion
- Pick from a catalog with animated thumbnails: the Sun, all 8 planets, or the full Solar System
- A live preview follows a reticle in the middle of the screen. Tap **Place here**, or tap the exact spot you want
- The reticle's colour shows how good the spot is: cyan = detected surface, amber = estimated surface, white = mid-air
- Works on most (In my house) shiny, glass, dark or plain surfaces.
- Dark or glossy floors (for example dark ceramic tiles): once any patch of the floor is detected, the whole floor is usable (up to 5 m from that patch)
- Surfaces stay usable while they are out of view (paused tracking)
- While placing, **− Size +** above the bar sets the size before dropping the object
- Detected surfaces are drawn as a subtle dot grid that brightens around the reticle
- Every object gets its own AR anchor, so it stays fixed in the room while you walk around
- Place up to 7 objects at once, including the same planet as many times as you like
- Collusion prevents objects from being placed inside other objects or surfaces.

### Interacting

- Tap an object to select it and open its info card
- Drag an object to move it; drag on empty space to rotate the selection
- Pinch with two fingers to resize, twist to rotate
- Or resize with the card's **Size** slider and − / + buttons (16 %–600 %)
- Objects are solid: a preview or a dragged object slides around the objects it runs into instead of going inside them, an object stops growing when it touches a neighbour, and placing is refused where there is no room. Each object takes up the area of its selection ring, from its base to its top, so objects on the table and on the floor below don't block each other
- Objects close together or behind each other on screen? Tap the same spot again to cycle through them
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

- **Occlusion:** detected real surfaces hide planets behind them (buggy). Name labels behind a surface are hidden too, and hidden planets can't be tapped through it
  - Walls are usually detected only in patches, so each detected wall occludes 1.5 m beyond its patch
  - Limitation: only surfaces that ARCore/ARKit detected as planes occlude. Plain walls that were never detected, furniture and people don't, because PocketAR doesn't expose a depth map. Point the phone at a wall for a moment (posters, frames and texture help) so it gets detected
- **People & object occlusion** (optional, off by default; turn it on in Settings): anything real that is in front of a planet hides it (your hand, other people, a chair, a cup), and anything behind it doesn't. Labels, orbits and glows are hidden too
  - **Depth map (ARCore Depth API):** ARCore estimates how far away every pixel of the camera image is (from the phone's movement, plus a ToF sensor where the phone has one). The app writes those real distances into the depth buffer, so the GPU decides per pixel whether the planet or the real thing is in front. This needs the depth-enabled PocketAR build (see [Building the native parts](#building-the-native-parts)) and a phone that supports ARCore Depth
  - **People segmentation (ML):** a MediaPipe model (`selfie_segmenter`) finds the pixels that belong to a person in every camera frame, on the phone, in a few milliseconds. It gives hands and bodies sharp edges and reacts faster than the depth map. Person pixels take their distance from the depth map; where there is none (no depth support, or a hand too close for depth), the person is treated as being right in front of the phone
  - Settings shows which of the two are working on your phone
  - Limitations: the depth map is coarse (about 160×120) and lags slightly behind fast movement, and without ARCore Depth only people (not furniture) occlude
- **Shadows:** planets cast soft shadows onto the real surface under them, from an imaginary ceiling light

### Settings

- Toggle orbits & axes, name labels, surface occlusion, shadows, people & object occlusion, and always showing detected surfaces
- Time speed: ¼×, 1×, 4×, 16×. The speed chip on the bottom bar steps through them in one tap, next to pause/play
- **UI size:** Small, Normal, Large or Huge (remembered between runs)
- **Rescan room** restarts AR, **Remove all** clears every object
- Fold-out tips for surfaces that are hard to detect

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
godot -- --demo=<catalog|settings|placing|place|air|info|multi|collide|under|under_off|depth|depth_off|people|people_far|webcam> [--view=Earth] [--shot=out.png] [--ui-scale=2] [--ui-size=0-3] [--webcam]
```

`under` pushes the placed object below the desk to check occlusion (it should be hidden). `under_off` shows the same scene with occlusion off. `collide` drops Mars on the spot where Earth already is (Mars should end up beside it). The desktop has no ARCore depth or phone camera, so `depth` and `people` feed hand-made data through the same occlusion path: `depth` puts a real object in front of the planet's left part (hidden there) and one behind its right part (still visible); `depth_off` is the same with occlusion off; `people` lays a hand-shaped person mask over the planet (it should be cut away in that shape); `people_far` uses the same mask, but the depth map says the person is behind the planet (it should stay whole). `--ui-size` previews a UI size without saving it.

**Webcam test:** `tools/webcam_segmenter.py` runs the same segmentation model on the computer's webcam and streams the result to the app. Install `mediapipe` and `opencv-python`, start the script, then run the app with `-- --webcam` (or `--demo=webcam --webcam`). Wherever the model sees a person, your webcam image is drawn over the scene, so your hand appears in front of the planets.

## Building the native parts

- **People segmentation plugin** (`android_plugins/people_segmenter`, Java + MediaPipe): `android\build\gradlew.bat -p android_plugins\people_segmenter assembleRelease` copies the AAR to `addons/people_segmenter/bin/`, and Android exports pick it up automatically.
- **Depth-enabled PocketAR:** PocketAR 0.0.2 doesn't turn on ARCore's Depth API. `native/pocketar-depth.patch` adds it: it enables `AR_DEPTH_MODE_AUTOMATIC` on supported phones and adds `depth_texture`, `depth_image` and `depth_display_transform` to `ARFramePacket`. Apply it to [PocketAR](https://github.com/doublesymmetry/pocketar) at revision `e572a7b`, build the Android library with SCons (`scons platform=android arch=arm64 target=template_debug` and `template_release`) and Gradle (`android/`), then copy the AARs over `addons/pocketar/bin/android/`. Without it the app still works, with people segmentation and surface occlusion only.

## Documentation

A study guide explaining how the app works is in [docs/PlanetsAR_StudyGuide.pdf](docs/PlanetsAR_StudyGuide.pdf).

## Course

CEN451 – Introduction to Mixed Reality Applications
