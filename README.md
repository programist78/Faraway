# Faraway

Faraway is a macOS menu bar app that uses active computer time to help you take regular breaks. Choose a work interval, adjust how reminders behave during calls, and track your completed breaks locally.

## What it does

- Counts active use and pauses during idle time, sleep, lock, and scheduled time off.
- Uses macOS camera-in-use status to adjust break reminders during calls according to your settings.
- Shows break overlays on connected displays and provides a hold-to-skip control.
- Provides menu bar controls, keyboard shortcuts, and a local break history.

## Quick start

You need macOS 14 (Sonoma) or later and a Swift toolchain that supports Swift 5.9 packages. Install the Xcode Command Line Tools with `xcode-select --install` if you need a Swift toolchain.

```sh
git clone https://github.com/programist78/Faraway.git
cd Faraway
./script/build_and_run.sh
```

The script builds and opens `dist/Faraway.app`. On first launch, use the setup window to choose your timer and meeting preferences. The **Take a Break Now** action in the Break menu lets you try an overlay without waiting for the timer.

## Develop and test

```sh
swift test
./script/build_and_run.sh --build-only
```

`--build-only` stages and locally signs `dist/Faraway.app` without launching it. Use a separate checkout if you have an app running from the same `dist` directory and want to rebuild independently.

- `Sources/Faraway` contains the SwiftUI views, timer, overlay services, and settings stores.
- `Tests/FarawayTests` covers settings, schedules, and behavior such as camera polling and break notifications.
- `Assets/Faraway.icns` is the icon bundled into the app.

## Privacy and permissions

Faraway processes activity and camera status locally. It reads whether a camera is in use, and its activity timer uses elapsed idle time. Preferences and aggregate break records are stored in macOS app preferences. Notifications use the macOS notification permission prompt. Launch at login is controlled in Settings.

## Contributing

For development checks and bug reports, see [Contributing](CONTRIBUTING.md).

## License

Faraway is available under the [MIT License](LICENSE).
