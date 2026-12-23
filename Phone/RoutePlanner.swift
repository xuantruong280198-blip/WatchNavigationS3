import Foundation
import Combine
import MapKit
import WatchConnectivity
import CoreLocation

struct RoutePoint: Codable {
    let latitude: Double
    let longitude: Double
}

struct RouteStepPayload: Codable {
    let instruction: String
    let endLatitude: Double
    let endLongitude: Double
}

struct NavigationPayload: Codable {
    let destinationName: String
    let points: [RoutePoint]
    let steps: [RouteStepPayload]
}

@MainActor
final class RoutePlanner: NSObject, ObservableObject, CLLocationManagerDelegate, WCSessionDelegate {
    @Published var query = ""
    @Published var results: [MKMapItem] = []
    @Published var selectedName = ""
    @Published var route: MKRoute?
    @Published var status = "Search for a destination"
    @Published var isSearching = false

    private let locationManager = CLLocationManager()
    private var currentLocation: CLLocation?
    private var pendingDestination: MKMapItem?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        currentLocation = locations.last
        if let destination = pendingDestination, currentLocation != nil {
            pendingDestination = nil
            calculateRoute(to: destination)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if pendingDestination != nil {
            status = "Could not get your location: \(error.localizedDescription)"
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor [weak self] in
            if let error {
                self?.status = "Apple Watch connection failed: \(error.localizedDescription)"
            } else if activationState == .activated {
                self?.status = "Apple Watch connection ready"
            }
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func search() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            status = "Enter a place or address."
            return
        }

        isSearching = true
        results = []
        route = nil
        selectedName = ""
        status = "Searching…"

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        request.region = MKCoordinateRegion(
            center: currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 32.8032, longitude: 130.7079),
            span: MKCoordinateSpan(latitudeDelta: 0.25, longitudeDelta: 0.25)
        )

        MKLocalSearch(request: request).start { [weak self] response, error in
            Task { @MainActor in
                guard let self else { return }
                self.isSearching = false
                self.results = response?.mapItems ?? []
                if let error {
                    self.status = error.localizedDescription
                } else {
                    self.status = self.results.isEmpty ? "No results found" : "Choose a destination"
                }
            }
        }
    }

    func calculateRoute(to item: MKMapItem) {
        guard let start = currentLocation else {
            pendingDestination = item
            status = "Waiting for iPhone GPS…"
            locationManager.requestLocation()
            return
        }

        pendingDestination = nil
        selectedName = item.name ?? "Destination"
        route = nil
        status = "Calculating route…"

        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: start.coordinate))
        request.destination = item
        request.transportType = .walking

        MKDirections(request: request).calculate { [weak self] response, error in
            Task { @MainActor in
                guard let self else { return }
                guard let route = response?.routes.first else {
                    self.status = error?.localizedDescription ?? "Route unavailable"
                    return
                }
                self.route = route
                self.status = "Route ready · \(Int(route.distance)) m"
            }
        }
    }

    func sendToWatch() {
        guard let route else {
            status = "Calculate a route first."
            return
        }
        guard WCSession.isSupported() else {
            status = "Apple Watch connectivity is not supported on this device."
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated else {
            status = "Waiting for Apple Watch connection…"
            return
        }
        guard session.isPaired, session.isWatchAppInstalled else {
            status = "Pair Apple Watch and install Watch Navigation first."
            return
        }

        let sourcePoints = route.polyline.points()
        let sourceCount = route.polyline.pointCount
        guard sourceCount > 0 else {
            status = "Route geometry is unavailable."
            return
        }

        // Adapt the sampling interval to the complete route length so long routes
        // are not cut off before the destination when the payload reaches its limit.
        var totalGeometryDistance: CLLocationDistance = 0
        if sourceCount > 1 {
            for index in 1..<sourceCount {
                let a = sourcePoints[index - 1].coordinate
                let b = sourcePoints[index].coordinate
                totalGeometryDistance += CLLocation(latitude: a.latitude, longitude: a.longitude)
                    .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
            }
        }

        let maximumPoints = 2500
        var points: [RoutePoint] = []

        if sourceCount >= maximumPoints {
            // Extremely detailed geometry: evenly sample the entire route and
            // always retain both endpoints instead of truncating the final leg.
            let lastSourceIndex = sourceCount - 1
            for sampleIndex in 0..<maximumPoints {
                let sourceIndex = Int(
                    (Double(sampleIndex) * Double(lastSourceIndex) / Double(maximumPoints - 1)).rounded()
                )
                let coordinate = sourcePoints[sourceIndex].coordinate
                points.append(RoutePoint(latitude: coordinate.latitude, longitude: coordinate.longitude))
            }
        } else {
            let availableIntervals = max(1, maximumPoints - sourceCount - 1)
            let spacing = max(18.0, totalGeometryDistance / Double(availableIntervals))
            let first = sourcePoints[0].coordinate
            points.append(RoutePoint(latitude: first.latitude, longitude: first.longitude))

            if sourceCount > 1 {
                for index in 1..<sourceCount {
                    let a = sourcePoints[index - 1].coordinate
                    let b = sourcePoints[index].coordinate
                    let start = CLLocation(latitude: a.latitude, longitude: a.longitude)
                    let end = CLLocation(latitude: b.latitude, longitude: b.longitude)
                    let distance = start.distance(from: end)
                    let divisions = max(1, Int(ceil(distance / spacing)))
                    for part in 1...divisions {
                        let fraction = Double(part) / Double(divisions)
                        points.append(RoutePoint(
                            latitude: a.latitude + (b.latitude - a.latitude) * fraction,
                            longitude: a.longitude + (b.longitude - a.longitude) * fraction
                        ))
                    }
                }
            }
        }
        let steps = route.steps.compactMap { step -> RouteStepPayload? in
            guard !step.instructions.isEmpty, step.polyline.pointCount > 0 else { return nil }
            let endpoint = step.polyline.points()[step.polyline.pointCount - 1].coordinate
            return RouteStepPayload(
                instruction: step.instructions,
                endLatitude: endpoint.latitude,
                endLongitude: endpoint.longitude
            )
        }

        let payload = NavigationPayload(
            destinationName: selectedName,
            points: points,
            steps: steps
        )

        do {
            let data = try JSONEncoder().encode(payload)
            WCSession.default.transferUserInfo(["route": data])
            status = "Route queued for Apple Watch"
        } catch {
            status = "Could not prepare route: \(error.localizedDescription)"
        }
    }
}
