import SwiftUI
import MapKit

struct ContentView: View {
    @EnvironmentObject private var planner: RoutePlanner

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                HStack {
                    TextField("Search place or address", text: $planner.query)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit { planner.search() }
                    Button(action: planner.search) {
                        Image(systemName: "magnifyingglass")
                    }
                    .disabled(planner.isSearching)
                }

                if let route = planner.route {
                    Map(
                        coordinateRegion: .constant(routeRegion(route)),
                        annotationItems: [DestinationPin(coordinate: route.destination.placemark.coordinate)]
                    ) { pin in
                        MapMarker(coordinate: pin.coordinate, tint: .red)
                    }
                    .frame(height: 220)

                    Text(planner.selectedName).font(.headline)
                    Button(action: planner.sendToWatch) {
                        Label("Send route to Apple Watch", systemImage: "applewatch")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Image(systemName: "map").font(.system(size: 54)).foregroundColor(.secondary)
                    Text("Plan a route on iPhone, then send it to your watch.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                }

                Text(planner.status).font(.footnote).foregroundColor(.secondary)
                List(planner.results.indices, id: \.self) { index in
                    let item = planner.results[index]
                    Button {
                        planner.calculateRoute(to: item)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(item.name ?? "Unknown place").font(.headline)
                            Text(item.placemark.title ?? "").font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding()
            .navigationTitle("Watch Navigation")
        }
    }

    private func routeRegion(_ route: MKRoute) -> MKCoordinateRegion {
        MKCoordinateRegion(route.polyline.boundingMapRect)
    }
}

private struct DestinationPin: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
}
