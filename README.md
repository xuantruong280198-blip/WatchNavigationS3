# WatchNavigationS3

Navigation companion for Apple Watch Series 3 (watchOS 8) with an iPhone route planner.

## Planned features
- Search destinations and calculate walking/driving routes on iPhone with MapKit.
- Send route coordinates and turn instructions to Apple Watch over WatchConnectivity.
- Watch map with current location, route, follow mode, Digital Crown zoom, and haptic turn alerts.

## Build
The GitHub Actions workflow uses a macOS runner and XcodeGen to generate an Xcode project and build the iOS/watchOS targets. Device installation requires signing with your Apple Developer account.

## Important
Map rendering uses Apple's MapKit. The interface is inspired by familiar navigation apps; it does not access Google Maps' private data or internal APIs.
