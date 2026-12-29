<div align="center">

# Eksen Player

**Radyo Eksen in your Mac menu bar. Hear a song you like, save it to Spotify in one click.**

<img src="docs/menu-bar.gif" width="330" alt="Song title sliding in and scrolling in the menu bar">

<img src="docs/screenshot.png" width="380" alt="Player window with the current song, a play button and the last five songs">

</div>

## Features

- **Live radio** from the menu bar, with no browser tab to keep open.
- **Song title in the menu bar** while playing. Long titles scroll, and new songs slide in from below.
- **Last five songs** with the time they played, so you can still save one you just missed.
- **One-click like.** The heart adds a song to your Spotify Liked Songs. Click it again to remove it.
- **Titles in step with the audio.** The station announces a song well before you hear it, so the app holds the title back to match.

The interface is in Turkish.

## Install

You need macOS 14 or later and Xcode.

```bash
git clone https://github.com/tekinnnnn/eksen-player.git
cd eksen-player
./build.sh
open build/Eksen.app
```

To keep it, move `build/Eksen.app` to your Applications folder.

If you received a built copy from someone else, macOS blocks the first launch because the app isn't notarized. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

## Connect Spotify

The radio works without Spotify. You only need this to like songs.

1. Create an app in the [Spotify Dashboard](https://developer.spotify.com/dashboard) and select **Web API**. The app owner needs Spotify Premium.
2. Add `eksen-player://callback` as a redirect URI.
3. Click **Spotify'ı bağla** in the player, paste your Client ID and click **Bağlan**.

### Share a build with friends

Save your Client ID in a file named `.client-id` before you run `./build.sh`. The app then goes straight to the Spotify sign-in, and each person connects their own account.

Spotify limits personal apps to the owner plus five people, and you have to add each of them under **User Management** in the dashboard. Git ignores `.client-id`.

## How it works

| Part | Approach |
| --- | --- |
| Audio | The station's HLS stream, played with `AVPlayer` |
| Song info | The JSON endpoints that radioeksen.com uses |
| Matching | Compares artist and title. Accepts remasters and radio edits, and skips covers, remixes and live versions |
| Sign-in | OAuth with PKCE. There is no client secret, and the refresh token is stored in the Keychain |
| Interface | SwiftUI and AppKit, with no third-party dependencies |

`./build.sh` runs the checks in `Checks/` before it builds a universal app for Apple silicon and Intel.

## Known limits

- The title delay is a fixed estimate, so a title can change a few seconds early or late.
- The song endpoints aren't a public API and may change without notice.
- Spotify access expires after 180 days. Connect again when the app asks.

## Disclaimer

This is an unofficial personal project. It isn't affiliated with Radyo Eksen or Spotify. The Radyo Eksen name, logo and broadcast belong to their owners.
