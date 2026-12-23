import Foundation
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
final class RoutePlanner: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var query = ""
    @Published var results: [MKMapItem] = []
    @Published var selectedName = ""
    @Published var route: MKRoute?
    @Published var status = "Search for a destination"
    @Published var isSearching = false
    private let locationManager = CLLocationManager()
    private var currentLocation: CLLocation?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
        if WCSession.isSupported() {
            WCSession.default.activate()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        currentLocation = locations.last
    }

    func search() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isSearching = true
        status = "Searching…"
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        request.region = MKCoordinateRegion(
            center: currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 32.8032, longitude: 130.7079),
            span: MKCoordinateSpan(latitudeDelta: 0.25, longitudeDelta: 0.25)
        )
        MKLocalSearch(request: request).start { [weak self] response, error in
            Task { @MainActor in
                self?.isSearching = false
                self?.results = response?.mapItems ?? []
                self?.status = error?.localizedDescription ?? (self?.results.isEmpty == true ? "No results found" : "Choose a destination")
            }
        }
    }

    func calculateRoute(to item: MKMapItem) {
        guard let start = currentLocation else {
            status = "Waiting for iPhone GPS…"
            locationManager.requestLocation()
            return
        }
        selectedName = item.name ?? "Destination"
        status = "Calculating route…"
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: start.coordinate))
        request.destination = item
        request.transportType = .walking
        MKDirections(request: request).calculate { [weak self] response, error in
            Task { @MainActor in
                guard let route = response?.routes.first else {
                    self?.status = error?.localizedDescription ?? "Route unavailable"
                    return
                }
                self?.route = route
                self?.status = "Route ready · \(Int(route.distance)) m"
            }
        }
    }

    func sendToWatch() {
        guard let route else {
            status = "Calculate a route first."
            return
        }
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else {
            status = "Connect Apple Watch and open the Watch app first."
            return
        }
        let sourcePoints = route.polyline.points()
        var points: [RoutePoint] = []
        let maximumPoints = 2500
        if route.polyline.pointCount > 0 {
            let first = sourcePoints[0].coordinate
            points.append(RoutePoint(latitude: first.latitude, longitude: first.longitude))
        }
        if route.polyline.pointCount > 1 {
            for index in 1..<route.polyline.pointCount {
                let a = sourcePoints[index - 1].coordinate
                let b = sourcePoints[index].coordinate
                let start = CLLocation(latitude: a.latitude, longitude: a.longitude)
                let end = CLLocation(latitude: b.latitude, longitude: b.longitude)
                let distance = start.distance(from: end)
                let divisions = max(1, Int(ceil(distance / 18.0)))
                for part in 1...divisions {
                    let fraction = Double(part) / Double(divisions)
                    let latitude = a.latitude + (b.latitude - a.latitude) * fraction
                    let longitude = a.longitude + (b.longitude - a.longitude) * fraction
                    points.append(RoutePoint(latitude: latitude, longitude: longitude))
                    if points.count >= maximumPoints { break }
                }
                if points.count >= maximumPoints { break }
            }
        }
        let steps = route.steps.filter { !$0.instructions.isEmpty }.compactMap { step -> RouteStepPayload? in
            guard step.polyline.pointCount > 0 else { return nil }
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
            status = "Could not prepare route"
        }
    }
}
