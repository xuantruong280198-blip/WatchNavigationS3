import SwiftUI
import MapKit

struct WatchMapView: View {
    @EnvironmentObject private var navigation: WatchNavigationModel
    @State private var crownZoom = 1.0

    var body: some View {
        VStack(spacing: 4) {
            Text(navigation.destination)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
            Map(coordinateRegion: .constant(navigation.zoomedRegion(scale: crownZoom)),
                showsUserLocation: true,
                annotationItems: mapPins) { item in
                MapAnnotation(coordinate: item.coordinate) {
                    if item.isDestination {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.red)
                    } else {
                        Circle().fill(Color.blue).frame(width: 4, height: 4)
                    }
                }
            }
            .focusable()
            .digitalCrownRotation($crownZoom, from: 0.5, through: 4.0, by: 0.1,
                                  sensitivity: .medium, isContinuous: false,
                                  isHapticFeedbackEnabled: true)
            Text(navigation.instruction)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .padding(4)
    }

    private var mapPins: [WatchPin] {
        guard !navigation.points.isEmpty else { return [] }
        let stride = max(1, navigation.points.count / 80)
        let routeDots = navigation.points.enumerated().compactMap { index, point -> WatchPin? in
            guard index % stride == 0, index != navigation.points.count - 1 else { return nil }
            return WatchPin(coordinate: point.coordinate, isDestination: false)
        }
        if let last = navigation.points.last {
            return routeDots + [WatchPin(coordinate: last.coordinate, isDestination: true)]
        }
        return routeDots
    }
}

private struct WatchPin: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let isDestination: Bool
}
