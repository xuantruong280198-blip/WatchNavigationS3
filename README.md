# WatchNavigationS3

An iPhone route planner with a companion Apple Watch navigation app, targeting iOS 15 and watchOS 8 (including Apple Watch Series 3).

## Current implementation
- Search places on iPhone with MapKit.
- Calculate walking directions from the iPhone's current GPS position.
- Send route coordinates and turn instructions to the paired Watch using WatchConnectivity.
- Show the current position, destination, sampled route markers, and turn guidance on the Watch.
- Use the Digital Crown to zoom and haptics when turn steps advance.
- Embed the single-target watchOS app in the iPhone app; the iPhone and Watch bundle identifiers are paired.

## Build and installation
- GitHub Actions generates the Xcode project with XcodeGen and builds separate iOS Simulator and watchOS Simulator targets.
- CI builds are unsigned simulator builds. They confirm compilation and packaging, but are not installable on a physical iPhone or Watch.
- Installing on real devices or distributing through TestFlight requires Apple signing, provisioning, and an appropriately configured Apple Developer account.

## Known limitations
- The Watch route is currently drawn as sampled blue map markers rather than a continuous route stroke, to retain compatibility with watchOS 8.
- Route planning currently requests walking directions only.
- Physical-device pairing, GPS behavior, haptics, and map performance still require testing on an actual Apple Watch Series 3.

## Map data
The app uses Apple's MapKit and does not access Google Maps' private data or internal APIs.
