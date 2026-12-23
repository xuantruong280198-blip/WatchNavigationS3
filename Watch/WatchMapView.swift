import SwiftUI
import MapKit

struct WatchMapView: View {
    @EnvironmentObject private var navigation: WatchNavigationModel
    @State private var crownZoom = 1.0

    var body: some View {
        ZStack {
            Map(
                coordinateRegion: .constant(navigation.zoomedRegion(scale: crownZoom)),
                showsUserLocation: true,
                annotationItems: mapPins
            ) { item in
                MapAnnotation(coordinate: item.coordinate) {
                    if item.isDestination {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.red)
                    } else {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 5, height: 5)
                    }
                }
            }
            .focusable()
            .digitalCrownRotation(
                $crownZoom,
                from: 0.5,
                through: 4.0,
                by: 0.1,
                sensitivity: .medium,
                isContinuous: false,
                isHapticFeedbackEnabled: true
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Text(navigation.destination)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.72))
                    .clipShape(Capsule())

                Spacer(minLength: 4)

                VStack(spacing: 2) {
                    Text(navigation.instruction)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    if let distance = navigation.distanceToNextStep, distance > 0 {
                        Text(distance >= 1000
                             ? String(format: "%.1f km", distance / 1000)
                             : "\(Int(distance)) m")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.yellow)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity)
                .background(Color.black.opacity(0.78))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
        }
    }

    private var mapPins: [WatchPin] {
        guard !navigation.points.isEmpty else { return [] }
        let lastIndex = navigation.points.count - 1
        let stride = max(1, Int(ceil(Double(navigation.points.count) / 180.0)))
        let routeDots = navigation.points.enumerated().compactMap { index, point -> WatchPin? in
            guard index % stride == 0, index != lastIndex else { return nil }
            return WatchPin(coordinate: point.coordinate, isDestination: false)
        }
        return routeDots + [
            WatchPin(coordinate: navigation.points[lastIndex].coordinate, isDestination: true)
        ]
    }
}

private struct WatchPin: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let isDestination: Bool
}
