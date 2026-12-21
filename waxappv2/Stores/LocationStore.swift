//
//  LocationStore.swift
//  waxappv2
//

import CoreLocation
import Foundation
import Observation

enum LocationStatus: Equatable {
  case idle
  case searching
  case active
  case manual_override
  case denied  // User denied location permission
}

@MainActor
@Observable
final class LocationStore: NSObject {

  // MARK: - Public State

  private(set) var location: AppLocation?

  /// Bumped each time a new position is set — a device fix or a place
  /// picked on the map — but not when only its name arrives. The weather
  /// is fetched per fix, so naming the place never triggers a refetch.
  private(set) var fixID = 0
  var locationStatus: LocationStatus = .idle
  private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined

  /// Controls whether automatic location requests are allowed.
  /// Set to true after onboarding and paywall are dismissed.
  var isLocationRequestEnabled: Bool = false

  // MARK: - Private

  private let locationManager: CLLocationManager
  private let geocoder: CLGeocoder

  // MARK: - Authorization Helpers
  private var isAuthorized: Bool {
    #if os(macOS)
      return authorizationStatus == .authorized
    #else
      return authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    #endif
  }

  private func isAuthorized(_ status: CLAuthorizationStatus) -> Bool {
    #if os(macOS)
      return status == .authorized
    #else
      return status == .authorizedWhenInUse || status == .authorizedAlways
    #endif
  }

  // MARK: - Coordinate Validation

  /// Validates that coordinates are within valid ranges
  /// - Parameters:
  ///   - lat: Latitude (-90 to 90)
  ///   - lon: Longitude (-180 to 180)
  /// - Returns: true if coordinates are valid
  private func isValidCoordinate(lat: Double, lon: Double) -> Bool {
    return lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180
  }

  // MARK: - Init

  override init() {
    self.locationManager = CLLocationManager()
    self.geocoder = CLGeocoder()

    super.init()

    locationManager.delegate = self
    // Weather is resolved on a grid of a kilometre or more, so a coarse
    // fix answers the question; it arrives from Wi-Fi and cell towers in a
    // fraction of the time a GPS-grade one takes.
    locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
    authorizationStatus = locationManager.authorizationStatus
  }

  // MARK: - Public Methods

  func requestAuthorization() {
    locationManager.requestWhenInUseAuthorization()
  }

  func requestLocation() {
    guard isAuthorized else {
      return
    }

    // A fix the system already holds from the last few minutes is as good
    // as a new one for the weather, and needs no wait at all.
    if let recent = locationManager.location,
      -recent.timestamp.timeIntervalSinceNow < Self.recentFixMaxAge,
      recent.horizontalAccuracy >= 0, recent.horizontalAccuracy < 3000
    {
      locationStatus = .searching
      Task { await handleLocationUpdate(recent) }
      return
    }

    // Stop any in-flight updates first so that startUpdatingLocation()
    // is guaranteed to produce a fresh location callback.
    locationManager.stopUpdatingLocation()
    locationStatus = .searching
    locationManager.startUpdatingLocation()
  }

  /// How old a cached system fix may be and still be used at launch.
  private static let recentFixMaxAge: TimeInterval = 10 * 60

  func setManualLocation(_ location: AppLocation) {
    // Validate coordinates before setting
    guard isValidCoordinate(lat: location.lat, lon: location.lon) else {
      #if DEBUG
        print("⚠️ Invalid coordinates: \(location.lat), \(location.lon)")
      #endif
      return
    }
    self.location = location
    fixID += 1
    locationStatus = .manual_override
  }

  func setManualLocation(lat: Double, lon: Double) async {
    // Validate coordinates
    guard isValidCoordinate(lat: lat, lon: lon) else {
      #if DEBUG
        print("⚠️ Invalid coordinates: \(lat), \(lon)")
      #endif
      return
    }

    #if DEBUG
      print("📍 Manual location set: \(lat), \(lon)")
    #endif
    // Publish the position at once so the weather starts loading; the
    // name follows when the geocoder answers.
    location = AppLocation(lat: lat, lon: lon, placeName: nil)
    fixID += 1
    locationStatus = .manual_override

    await nameLocation(lat: lat, lon: lon)
  }

  func setManualLocation(coordinate: CLLocationCoordinate2D) async {
    await setManualLocation(lat: coordinate.latitude, lon: coordinate.longitude)
  }

  func clearManualLocation() {
    // Clear location and reset status for both manual and device locations
    // This allows the location button to force a fresh location request
    location = nil
    locationStatus = .idle

    // After clearing, request a fresh device location
    requestLocation()
  }

  // MARK: - Private Methods

  private func reverseGeocode(lat: Double, lon: Double) async -> String? {
    let clLocation = CLLocation(latitude: lat, longitude: lon)

    do {
      #if DEBUG
        print("🔍 Starting reverse geocode for: \(lat), \(lon)")
      #endif
      let placemarks = try await geocoder.reverseGeocodeLocation(clLocation)
      #if DEBUG
        print("🔍 Received \(placemarks.count) placemark(s)")
      #endif

      if let placemark = placemarks.first {
        let formattedName = formatPlaceName(from: placemark)
        #if DEBUG
          print("✅ Formatted place name: \(formattedName)")
        #endif
        return formattedName
      } else {
        #if DEBUG
          print("⚠️ No placemarks returned")
        #endif
      }
    } catch {
      #if DEBUG
        print("❌ Geocoding failed: \(error.localizedDescription)")
        if let clError = error as? CLError {
          print("❌ CLError code: \(clError.code.rawValue)")
        }
      #endif
    }

    return nil
  }

  private func formatPlaceName(from placemark: CLPlacemark) -> String {
    if let locality = placemark.locality {
      if let area = placemark.subLocality ?? placemark.administrativeArea {
        return "\(locality), \(area)"
      }
      return locality
    }

    if let name = placemark.name {
      return name
    }

    if let area = placemark.administrativeArea {
      return area
    }

    return "Unknown Location"
  }

  private func handleLocationUpdate(_ clLocation: CLLocation) async {
    locationManager.stopUpdatingLocation()

    let lat = clLocation.coordinate.latitude
    let lon = clLocation.coordinate.longitude

    #if DEBUG
      print("📍 Location updated: \(lat), \(lon)")
    #endif

    // Publish the position before naming it: the weather needs only the
    // coordinates, and reverse geocoding can take seconds. Keep the old
    // name while the new one is looked up if the user hasn't moved far.
    let keptName = location.flatMap { old in
      clLocation.distance(from: old.clLocation) < 2000 ? old.placeName : nil
    }
    location = AppLocation(lat: lat, lon: lon, placeName: keptName)
    // A new fix ID even for the same coordinates, so a tap on the
    // location button always refreshes the weather.
    fixID += 1
    locationStatus = .active

    await nameLocation(lat: lat, lon: lon)
  }

  /// Fills in the place name for the position just published, unless the
  /// position has changed again in the meantime.
  private func nameLocation(lat: Double, lon: Double) async {
    let fix = fixID
    let placeName = await reverseGeocode(lat: lat, lon: lon)
    guard fix == fixID, let current = location, current.lat == lat, current.lon == lon else { return }
    if let placeName { location?.placeName = placeName }

    #if DEBUG
      print("📍 Location named: \(placeName ?? "Unknown")")
    #endif
  }
}

// MARK: - CLLocationManagerDelegate

extension LocationStore: CLLocationManagerDelegate {

  nonisolated func locationManager(
    _ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]
  ) {
    guard let clLocation = locations.last else { return }

    Task { @MainActor in
      await self.handleLocationUpdate(clLocation)
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // Only handle permanent failures, not transient ones
    // CLError.locationUnknown is temporary - location services will keep trying
    if let clError = error as? CLError {
      switch clError.code {
      case .locationUnknown:
        // Temporary error - location services are still trying
        #if DEBUG
          print("📍 Location temporarily unavailable, still searching...")
        #endif
        return
      case .denied:
        // User denied permission
        manager.stopUpdatingLocation()
        Task { @MainActor in
          self.locationStatus = .denied
        }
        return
      default:
        break
      }
    }

    #if DEBUG
      print("❌ Location error: \(error.localizedDescription)")
    #endif
    manager.stopUpdatingLocation()
    Task { @MainActor in
      if self.locationStatus == .searching {
        self.locationStatus = self.location != nil ? .active : .idle
      }
    }
  }

  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    let status = manager.authorizationStatus

    Task { @MainActor in
      self.authorizationStatus = status

      // Update status if denied
      if status == .denied || status == .restricted {
        self.locationStatus = .denied
      }

      // Only auto-request location if enabled (after onboarding/paywall dismissed)
      if self.isAuthorized(status) && self.isLocationRequestEnabled {
        if self.locationStatus != .manual_override, self.locationStatus != .searching,
          self.location == nil
        {
          self.requestLocation()
        }
      }
    }
  }
}
