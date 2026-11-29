# NotchHider

A tiny menu bar app for notched MacBooks that moves the **whole menu bar below the notch**, so no menu items or status icons get hidden behind the camera housing. Turn it on all the time, or have it kick in only when you push the mouse to the top of the screen.

## Features

- **Always below notch**: the full-width menu bar is visible at all times.
- **Below notch when mouse at top**: the screen stays full size until the cursor is pinned to the top edge, then drops below the notch. It returns to full size after the cursor has been away from the top for a moment.
- **Off**: does nothing.
- Lives in the menu bar, no Dock icon. Remembers your last choice.

## Requirements

- A MacBook with a notch (14"/16" MacBook Pro, or a MacBook Air with a notch).
- Xcode command line tools to build from source: `xcode-select --install`.

## Build and run

```sh
git clone https://github.com/StareIntoTheBeard/notchhider.git
cd notchhider
bash build.sh
```

`build.sh` compiles the app and its helper, signs them ad hoc, and launches `NotchHider.app`. Click the icon in the menu bar and pick a mode. To keep it, move `NotchHider.app` to `/Applications`.

Because the build is only ad-hoc signed, another Mac will block it until you right-click the app and choose **Open**. To distribute a build that opens without warnings, see [Signing](#signing-and-notarizing).

## How it works

macOS has a compatibility mode, the one behind **Get Info > Scale to fit below built-in camera**, that shrinks the whole screen to the area under the camera housing. Apps can opt in with the `NSPrefersDisplaySafeAreaCompatibilityMode` Info.plist key, and the system turns the mode on when an opted-in app puts a window behind the camera housing.

NotchHider is two small apps:

- **`NotchHider.app`** is the menu bar controller. It watches the cursor and starts or stops the helper.
- **`NotchShim.app`** (inside `NotchHider.app/Contents/Helpers`) is an invisible helper. It opts in to the compatibility mode and keeps a nearly transparent window over the notch.

While the helper runs, macOS scales the screen to fit below the camera. When it quits, the screen returns to normal.

## Things to know

- When the mode is on, the screen is scaled down with black borders on the top and sides. That is how Apple's compatibility mode works.
- Switching in and out causes a brief visual change, so hover mode is noticeable by design.
- Only screens that report a notch (a safe-area inset at the top) are affected. External displays are left alone.

## Signing and notarizing

To share a build that others can open normally you need an Apple Developer account, a **Developer ID Application** certificate, and notarization credentials. The setup steps are in the comments at the top of [`sign.sh`](sign.sh).

```sh
bash build.sh
IDENTITY="Developer ID Application: Your Name (TEAMID)" bash sign.sh
```

This signs the helper and the app, notarizes with Apple, staples the ticket, and produces `NotchHider.zip`.

## Project layout

| File | Purpose |
| --- | --- |
| `NotchHider.swift` | Menu bar app and hover logic |
| `NotchShim.swift` | Invisible helper that triggers the compatibility mode |
| `build.sh` | Builds and launches the app |
| `sign.sh` | Developer ID signing and notarization |

## License

MIT, see [LICENSE](LICENSE).
