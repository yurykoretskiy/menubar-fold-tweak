<!-- #claude -->
# Setup guide

How to set up MenuBarFold, what every setting does, what I chose for my Mac and what still glitches. Use it to copy my setup or to adapt it to yours.

[Before you start](#before-you-start) · [Set it up](#set-it-up-on-your-mac) · [Settings](#settings) · [My case](#what-was-made-for-my-case) · [Known glitches](#known-glitches-and-what-to-do) · [Not checked yet](#not-checked-yet)

## Before you start

- You need macOS 14 or later. I run it on macOS 27.
- In System Settings → Menu Bar, turn **Show menu bar background** off.
- Use the Solar Gradients wallpaper or a solid color. Other picture wallpapers aren't supported.
- Allow Accessibility when the app asks. It needs this to find the menus and icons. It doesn't need Screen Recording or the microphone.

## Set it up on your Mac

There is no one-click install yet. These steps come from the build scripts, and nobody has tried them on another Mac. The easiest way is to give the project to your AI agent and ask it to go in this order:

1. Download the project:
   ```sh
   git clone https://github.com/yurykoretskiy/menubar-fold-tweak.git
   cd menubar-fold-tweak
   ```
2. Put your screen sizes and menu bar height (`strip`), in pixels, into the `displays` line of `scripts/prepare-solar-claude.swift`. It now has mine.
3. Build the app:
   ```sh
   scripts/build-app
   ```
   Without your own signing certificate it still builds, but macOS asks for Accessibility again after each new build. If you have one, put its name in `MENUBARFOLD_SIGNING_IDENTITY`.
4. Open `.build/MenuBarFold.app` and allow Accessibility.
5. Turn the tweaks on one at a time and check each display.

## Settings

Right-click the framed button next to the clock.

| Setting | What it does | My choice |
|---|---|---|
| Fold Menus Behind the App Name | Hides File, Edit, View and the rest until you click » | On |
| Hide Apple Logo Too | Hides the logo together with the menus | Off |
| Soften Logo and App Name | Makes both a little greyer | On |
| Keep Widgets Folded | Goes back to only the clock at launch and when you switch apps | On |
| My Button: Keep My Last Press | Hidden icons stay the way you left them | Selected |
| MenuBarFold: Always Unfolded | Reopens the hidden icons when macOS folds them | Not used |
| macOS: Auto-Hide | Leaves the hidden icons to macOS | Not used |
| Start at Login | Starts with your Mac | On |

While **Keep Widgets Folded** is on, it comes first. The three choices for hidden icons matter when it's off.

## What was made for my case

- A MacBook with a notch and a vertical external display.
- Wallpaper pieces prepared for exactly these two screens: 2940 × 1912 and 900 × 1600 pixels.
- A small time correction, so the wallpaper piece matches the time of day where I live.

## Known glitches and what to do

| Glitch | What happens | What to do |
|---|---|---|
| **Microphone recording** | macOS can show an orange indicator that pushes the icons sideways. They jump, and the cover can be late for a moment. It depends on the app you dictate with. I made it smaller, but didn't fully fix it. | Nothing to fix by hand. The cover follows the icons to their new place. |
| **Wallpaper changes** | The covered part can look slightly different for a while. | Use a solid color if it bothers you. |
| **Full screen** | It doesn't work there, on purpose. | Use a large window instead of full screen. |
| **Long menus** | Opening the app menus can close the icons to make room. | Fold the menus, then open the icons again. |
| **No room for «** | A very long menu can leave no space for the closing arrow. | Move the pointer away from the bar after closing the menu. |

To turn everything off, choose **Quit MenuBarFold** in the settings. Your original menu bar is still underneath.

## Not checked yet

- Starting by itself after a real restart.
- Microphone recording while only the clock is showing.
- Going back to only the clock on every app switch.
- Any Mac other than mine.
