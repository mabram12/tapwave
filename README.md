# Tapwave

An original four-lane rhythm tapping game for iOS (SwiftUI + SpriteKit).

- **Procedural music**: every song is composed on-device from a seed (chord progression, drums, bass, pad and a lead melody) and rendered by a small software synth. No licensed or bundled audio.
- **Charts follow the music**: notes are generated from the lead melody, so every tap lands on a sound.
- **8 campaign levels** (88 to 150 BPM) plus a **Daily Remix** that changes every day.
- Scoring with Perfect / Great / Good windows, combo multiplier (up to 4x), health bar, grades (S+ to D) and stars.
- **Skins**: Neon (free), Mint and Ember (earn stars), Sunset Drive, Glacier, Arcade and Aurora (StoreKit 2 non-consumables) plus an All Skins bundle.
- Settings: note speed, audio offset calibration, haptics.

## Install (Sideloadly)

Every push to `main` builds an unsigned `Tapwave.ipa` and attaches it to the `latest` prerelease. Download it and sign it with Sideloadly.

## Tester unlock

Sideloaded builds can't make App Store purchases. In CI builds (`SIDELOAD_BUILD`), open Settings and tap **Version** 7 times to reveal a "Tester unlock" toggle that unlocks every skin. The toggle is compiled out of App Store builds.

## StoreKit product IDs

| Product | ID |
|---|---|
| Sunset Drive | `com.mabram12.tapwave.skin.sunset` |
| Glacier | `com.mabram12.tapwave.skin.glacier` |
| Arcade | `com.mabram12.tapwave.skin.arcade` |
| Aurora | `com.mabram12.tapwave.skin.aurora` |
| All Skins Bundle | `com.mabram12.tapwave.skins.all` |

## Building locally

```sh
brew install xcodegen
xcodegen generate
open Tapwave.xcodeproj
```
