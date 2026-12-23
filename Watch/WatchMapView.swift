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
                annotationItems: destinationAnnotations) { item in
                MapAnnotation(coordinate: item.coordinate) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.red)
                }
            }
            .focusable()
            .digitalCrownRotation($crownZoom, from: 0.5, through: 4.0, by: 0.1, sensitivity: .medium, isContinuous: false, isHaptic常: true)
            Text(navigation.instruction)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .padding(4)
    }

    private var destinationAnnotations: [WatchPin] {
        guard let last = navigation.points.last else { return [] }
        return [WatchPin(coordinate: last.coordinate)]
    }
}

private struct WatchPin: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
}
