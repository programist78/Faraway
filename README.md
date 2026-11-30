# Faraway

Faraway is a privacy-first macOS menu-bar app for regular eye and movement breaks. It counts active computer use, avoids covering video calls, and presents a calm full-screen break on every connected display.

## What the MVP includes

- Active-use countdown that pauses during sleep, lock, manual pauses, schedules, and inactivity
- Local camera-in-use status checks without opening the camera or receiving frames
- An unobtrusive meeting banner and five-minute follow-up behavior
- Full-screen, always-on-top overlays across all connected displays
- A 2-second hold-to-skip emergency path with a recorded reason
- Menu-bar controls, keyboard shortcuts, onboarding, settings, and local statistics
- Launch-at-login support through the native macOS service
- An entirely English interface

## Run locally

Use the Codex **Run** action or run:

```sh
./script/build_and_run.sh
```

The script builds a SwiftPM executable, stages `dist/Faraway.app`, and opens it as a normal macOS application bundle.

The generated brand master is stored at `Assets/FarawayIcon-master.png`. The complete macOS icon resource is stored at `Assets/Faraway.icns` and is embedded into the staged app bundle automatically.

## Privacy

Faraway has no account, server, telemetry, camera capture, microphone access, screen capture, or key logging. It stores only preferences and aggregate break records in local app preferences.
