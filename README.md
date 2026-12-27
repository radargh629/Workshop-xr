# Canopy Climb VR

A first playable standalone VR climbing playground for Meta Quest, built with Godot 4.8 and OpenXR.

## Gameplay

- Move by putting either tracked controller hand against a surface and moving your arm in the opposite direction.
- Push down against the ground to jump.
- Climb the tree trunks, branches, blocks and monkey bars.
- Reach the gold platform at the top of the course.
- Falling below the course returns you to the spawn deck.

There is no joystick locomotion in this first version. The movement is intentionally based on physical hand contact, inspired by arm-swing climbing games.

## Build an APK

The repository includes a GitHub Actions workflow at .github/workflows/build-apk.yml.

1. Open the Actions tab in the repository.
2. Select Build Quest APK.
3. Choose Run workflow (or wait for a build after a push to main).
4. Download the CanopyClimbVR-APK artifact from the completed run.
5. Extract the APK and sideload it to the Quest.

The workflow downloads Godot 4.8 and its matching export templates, installs the Android build tools, and exports an arm64 OpenXR APK. A debug signing key is generated during the workflow for testing.

## Controls

There are no button combinations to memorise. Push your hands against the floor, poles, platforms, tree trunks and bars to move. The controllers should be tracked with their grip poses.

## Notes

- This is an early prototype; controller collision and locomotion will need tuning on the headset.
- The APK is a test build, not a Play Store or Meta Store release.
- The current export uses the standard OpenXR path. Vendor-specific Quest features can be added later.
