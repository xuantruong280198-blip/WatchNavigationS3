import Foundation
import WatchConnectivity
import CoreLocation
import MapKit
import WatchKit

struct WatchRoutePoint: Codable {
    let latitude: Double
    let longitude: Double
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

struct WatchRoutePayload: Codable {
    let destinationName: String
    let points: [WatchRoutePoint]
    let instructions: [String]
    let distances: [Double]
}

final class WatchNavigationModel: NSObject, ObservableObject, WCSessionDelegate, CLLocationManagerDelegate {
    @Published var destination = "Waiting for route"
    @Published var points: [WatchRoutePoint] = []
    @Published var instruction = "Send a route from your iPhone"
    @Published var location: CLLocation?
    @Published var routeReceived = false
    private let locationManager = CLLocationManager()
    private var stepIndex = 0
    private var instructions: [String] = []
    private var distances: [Double] = []

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        location = latest
        updateGuidance()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        guard let data = message["route"] as? Data,
              let payload = try? JSONDecoder().decode(WatchRoutePayload.self, from: data) else { return }
        DispatchQueue.main.async {
            self.destination = payload.destinationName
            self.points = payload.points
            self.instructions = payload.instructions
            self.distances = payload.distances
            self.stepIndex = 0
            self.instruction = payload.instructions.first ?? "Follow the route"
            self.routeReceived = true
            WKInterfaceDevice.current().play(.notification)
        }
    }

    private func updateGuidance() {
        guard let location, stepIndex < instructions.count else { return }
        let remaining = distances.indices.contains(stepIndex) ? distances[stepIndex] : 0
        if remaining < 45 {
            stepIndex += 1
            if instructions.indices.contains(stepIndex) {
                instruction = instructions[stepIndex]
                WKInterfaceDevice.current().play(.directionUp)
            } else {
                instruction = "You have arrived"
                WKInterfaceDevice.current().play(.success)
            }
        }
    }

    func zoomedRegion(scale: Double) -> MKCoordinateRegion {
        let center = location?.coordinate ?? points.first?.coordinate ?? CLLocationCoordinate2D(latitude: 32.8032, longitude: 130.7079)
        let span = max(0.002, min(0.08, 0.02 / scale))
        return MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span))
    }
}
