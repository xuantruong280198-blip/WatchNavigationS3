import Foundation
import Combine
import WatchConnectivity
import CoreLocation
import MapKit
import WatchKit

struct WatchRoutePoint: Codable {
    let latitude: Double
    let longitude: Double
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct WatchRouteStep: Codable {
    let instruction: String
    let endLatitude: Double
    let endLongitude: Double
    var endpoint: CLLocation {
        CLLocation(latitude: endLatitude, longitude: endLongitude)
    }
}

struct WatchRoutePayload: Codable {
    let destinationName: String
    let points: [WatchRoutePoint]
    let steps: [WatchRouteStep]
}

final class WatchNavigationModel: NSObject, ObservableObject, WCSessionDelegate, CLLocationManagerDelegate {
    @Published var destination = "Waiting for route"
    @Published var points: [WatchRoutePoint] = []
    @Published var instruction = "Send a route from your iPhone"
    @Published var location: CLLocation?
    @Published var routeReceived = false
    @Published var distanceToNextStep: CLLocationDistance?

    private let locationManager = CLLocationManager()
    private var steps: [WatchRouteStep] = []
    private var stepIndex = 0

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = 5
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()

        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, latest.horizontalAccuracy >= 0 else { return }
        let previous = location
        location = latest
        updateGuidance(previousLocation: previous)
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receiveRoute(message)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        receiveRoute(userInfo)
    }

    private func receiveRoute(_ message: [String: Any]) {
        guard let data = message["route"] as? Data,
              let payload = try? JSONDecoder().decode(WatchRoutePayload.self, from: data),
              !payload.points.isEmpty else { return }

        DispatchQueue.main.async {
            self.destination = payload.destinationName
            self.points = payload.points
            self.steps = payload.steps
            self.stepIndex = 0
            self.routeReceived = true
            self.instruction = payload.steps.first?.instruction ?? "Follow the route"
            self.distanceToNextStep = nil
            WKInterfaceDevice.current().play(.notification)
        }
    }

    private func updateGuidance(previousLocation: CLLocation?) {
        guard let current = location, !steps.isEmpty else { return }

        while steps.indices.contains(stepIndex) {
            let target = steps[stepIndex].endpoint
            let distance = current.distance(from: target)
            distanceToNextStep = distance

            let previousDistance = previousLocation?.distance(from: target)
            let passedEndpoint: Bool
            if let previousDistance {
                passedEndpoint = previousDistance <= 55 && distance > previousDistance + 8
            } else {
                passedEndpoint = false
            }

            guard distance <= 35 || passedEndpoint else { return }

            stepIndex += 1
            if steps.indices.contains(stepIndex) {
                instruction = steps[stepIndex].instruction
                WKInterfaceDevice.current().play(.directionUp)
            } else {
                instruction = "You have arrived"
                distanceToNextStep = 0
                WKInterfaceDevice.current().play(.success)
                return
            }
        }
    }

    func zoomedRegion(scale: Double) -> MKCoordinateRegion {
        let center = location?.coordinate ?? points.first?.coordinate
            ?? CLLocationCoordinate2D(latitude: 32.8032, longitude: 130.7079)
        let span = max(0.0015, min(0.08, 0.02 / scale))
        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
        )
    }
}
