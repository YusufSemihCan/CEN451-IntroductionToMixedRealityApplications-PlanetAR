# Planets AR

An augmented reality Solar System app for Android, made for the **CEN451 – Introduction to Mixed Reality Applications** course.

Point your phone at a table or the floor, pick a planet (or the whole Solar System), and place it in your room. Tap a planet to see facts about it.

![Saturn placed on a table](docs/images/saturn.png)

## Features

- Detects surfaces like tables, floors and walls
- Place up to 7 objects at once: any planet, the Sun, or the full Solar System (Earth comes with its Moon)
- Still works on shiny or plain surfaces: it extends a partly detected table, or places objects in mid-air
- Select any object to move, resize, rotate, copy or delete it on its own
- Place the same planet as many times as you like
- Objects close together? Tap the same spot again to cycle through them
- Planets orbit at their real relative speeds, and you can speed up time

## Built With

- [Godot 4.7](https://godotengine.org/)
- [PocketAR](addons/pocketar/) addon (ARCore / ARKit)

## How to Run

1. Open the project in Godot 4.7.
2. Press **Play** to try it on desktop (it uses a recorded scene, and the mouse acts as touch).
3. To run it on a phone, export to Android from **Project → Export**.

## Course

CEN451 – Introduction to Mixed Reality Applications
