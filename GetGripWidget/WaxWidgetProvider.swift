//
//  WaxWidgetProvider.swift
//  GetGripWidget
//
//  Builds the widget's timeline the same way the app builds its main screen:
//  the user's own wax library from the App Group, ten days of weather behind
//  and a day and a half ahead, the snow classifier, and the recommender.
//

import CoreLocation
import MapKit
import WidgetKit

// MARK: - Entry

struct DomainPick: Sendable {
  let domain: WaxDomain
  let top: WaxRecommendation?
  let alternatives: [WaxProduct]
  let preparation: PreparationAdvice?
  /// Which wax to use when, over the coming hours.
  let stretches: [WaxStretch]
  /// When another wax takes over, or how long this one is good for.
  let verdict: OutlookVerdict?
}

struct WaxEntry: TimelineEntry {
  enum State: Sendable, Equatable {
    case ready
    /// No subscription or lifetime unlock.
    case locked
    /// "Fixed place" chosen but no place picked yet.
    case needsPlace
    /// Neither the widget nor the app has a location to use.
    case needsLocation
    case weatherUnavailable
  }

  let date: Date
  let state: State
  let choice: WidgetWaxChoice
  /// The app's last-used domain, used by "Automatic" when there is room for one.
  let preferredDomain: WaxDomain
  let placeName: String?
  let temperatureC: Int?
  let snowType: SnowType?
  let usesFahrenheit: Bool
  let grip: DomainPick?
  let glide: DomainPick?
  /// The coming hours, this one first; empty when only now is known.
  let hours: [OutlookHour]

  func pick(for domain: WaxDomain) -> DomainPick? {
    domain == .grip ? grip : glide
  }

  /// The domains this entry should show, given room for one or for two.
  func domains(roomForTwo: Bool) -> [WaxDomain] {
    switch choice {
    case .grip: return [.grip]
    case .glide: return [.glide]
    case .both: return [.grip, .glide]
    case .automatic: return roomForTwo ? [.grip, .glide] : [preferredDomain]
    }
  }

  private var display: TemperatureDisplay {
    TemperatureDisplay(unit: usesFahrenheit ? .fahrenheit : .celsius)
  }

  var temperatureText: String? {
    temperatureC.map { display.string(fromCelsius: $0) }
  }

  /// The two ends of a range as "−8°" and "−3°", in the user's unit and
  /// with a true minus sign; `to` is nil for a single-point wax.
  func rangeEnds(_ range: TempRangeC) -> (from: String, to: String?) {
    let from = Self.typographic(display.degreesOnlyString(fromCelsius: range.min))
    guard range.min != range.max else { return (from, nil) }
    return (from, Self.typographic(display.degreesOnlyString(fromCelsius: range.max)))
  }

  /// "−8° to −3°" for VoiceOver and the inline complication.
  func rangeText(_ range: TempRangeC) -> String {
    let ends = rangeEnds(range)
    guard let to = ends.to else { return ends.from }
    return "\(ends.from)–\(to)"
  }

  /// "−6 °C" with a true minus sign, which sits level with the digits.
  var temperatureDisplayText: String? {
    temperatureText.map(Self.typographic)
  }

  /// "−6°" without the unit letter, for tight spaces like the circular complication.
  var temperatureDegreesText: String? {
    temperatureC.map { Self.typographic(display.degreesOnlyString(fromCelsius: $0)) }
  }

  /// "−3°" now, without the unit, for the smallest widget.
  var degreesText: String? {
    temperatureC.map { Self.typographic(display.degreesOnlyString(fromCelsius: $0)) }
  }

  /// "−3°" for one of the coming hours.
  func degreesText(_ hour: OutlookHour) -> String {
    Self.typographic(display.degreesOnlyString(fromCelsius: hour.conditions.temperatureC))
  }

  private static func typographic(_ text: String) -> String {
    text.replacingOccurrences(of: "-", with: "\u{2212}")
  }
}

// MARK: - Provider

struct WaxWidgetProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> WaxEntry {
    .sample(choice: .automatic)
  }

  func snapshot(for configuration: WaxWidgetIntent, in context: Context) async -> WaxEntry {
    if context.isPreview { return .sample(choice: configuration.waxChoice) }
    return await makeEntry(for: configuration)
  }

  func timeline(for configuration: WaxWidgetIntent, in context: Context) async -> Timeline<WaxEntry> {
    let entries = await makeEntries(for: configuration)
    // Snow changes over hours, not minutes. Retry sooner after a failure.
    let minutes = entries.first?.state == .ready ? 60 : 20
    let next = Date().addingTimeInterval(TimeInterval(minutes * 60))
    return Timeline(entries: entries, policy: .after(next))
  }

  // MARK: Building entries

  private func makeEntry(for configuration: WaxWidgetIntent) async -> WaxEntry {
    await makeEntries(for: configuration, count: 1)[0]
  }

  /// One entry an hour for the rest of the day, so the widget turns over to
  /// the next wax on time even when the system refreshes it late. Never empty.
  private func makeEntries(
    for configuration: WaxWidgetIntent, count: Int = WaxOutlook.dayHours
  ) async -> [WaxEntry] {
    let shared = SharedAppState.load() ?? .initial

    func message(_ state: WaxEntry.State, place: String? = nil) -> [WaxEntry] {
      [
        WaxEntry(
          date: Date(), state: state, choice: configuration.waxChoice,
          preferredDomain: shared.activeDomain, placeName: place,
          temperatureC: nil, snowType: nil, usesFahrenheit: shared.usesFahrenheit,
          grip: nil, glide: nil, hours: [])
      ]
    }

    guard shared.hasAccess else { return message(.locked) }

    let place: SharedPlace
    let placeSource: String
    switch configuration.locationMode {
    case .fixed:
      guard let chosen = configuration.place else { return message(.needsPlace) }
      place = chosen.sharedPlace
      placeSource = "fixed place"
    case .current:
      let manager = CLLocationManager()
      guard let current = await currentPlace(fallback: shared.lastPlace) else {
        WidgetDiagnostics(
          date: Date(), placeSource: "current location (authorized: \(manager.isAuthorizedForWidgetUpdates))",
          placeName: nil, weatherError: nil, usedAppWeather: false, result: "no location").save()
        return message(.needsLocation)
      }
      place = current
      placeSource = manager.isAuthorizedForWidgetUpdates ? "current location" : "app's last place (widget has no location access)"
    }

    let loaded = await OutlookLoader.load(for: place, shared: shared)
    let result: String
    if loaded.outlook.isEmpty {
      result = shared.lastConditions == nil
        ? "unavailable: the app has shared no weather yet"
        : "unavailable: the app's weather is too old or for another place"
    } else {
      result = loaded.usedAppWeather ? "used the app's weather" : "ok (\(loaded.pointCount) hours)"
    }
    WidgetDiagnostics(
      date: Date(), placeSource: placeSource, placeName: place.name,
      weatherError: loaded.error, usedAppWeather: loaded.usedAppWeather, result: result).save()

    guard !loaded.outlook.isEmpty else { return message(.weatherUnavailable, place: place.name) }

    return loaded.outlook.hours.prefix(count).map { hour in
      WaxEntry(
        hour: hour, outlook: loaded.outlook, choice: configuration.waxChoice,
        placeName: place.name, shared: shared)
    }
  }

  /// The device's location when the user has allowed widgets to use it,
  /// otherwise the place the app last showed.
  private func currentPlace(fallback: SharedPlace?) async -> SharedPlace? {
    let manager = CLLocationManager()
    guard manager.isAuthorizedForWidgetUpdates,
      let location = await freshLocation() ?? manager.location
    else { return fallback }

    // Reuse the app's name for the spot when the widget is standing on it.
    if let fallback,
      location.distance(from: CLLocation(latitude: fallback.latitude, longitude: fallback.longitude)) < 3000
    {
      return SharedPlace(
        latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
        name: fallback.name)
    }

    let name = await placeName(for: location) ?? String(localized: "Widget_CurrentLocation")
    return SharedPlace(
      latitude: location.coordinate.latitude, longitude: location.coordinate.longitude, name: name)
  }

  /// Asks for a current fix rather than trusting a cached one, so the
  /// widget follows you; gives up after a few seconds.
  private func freshLocation() async -> CLLocation? {
    await withTaskGroup(of: CLLocation?.self) { group in
      group.addTask {
        do {
          for try await update in CLLocationUpdate.liveUpdates() {
            if let location = update.location, location.horizontalAccuracy < 3000 { return location }
          }
        } catch {}
        return nil
      }
      group.addTask {
        try? await Task.sleep(for: .seconds(6))
        return nil
      }
      let first = await group.next() ?? nil
      group.cancelAll()
      return first
    }
  }

  private func placeName(for location: CLLocation) async -> String? {
    guard let request = MKReverseGeocodingRequest(location: location),
      let item = try? await request.mapItems.first
    else { return nil }
    return item.address?.shortAddress ?? item.name
  }
}

// MARK: - Entry for an hour

extension WaxEntry {
  /// The entry shown from `hour` on, looking half a day ahead from there.
  init(
    hour: OutlookHour, outlook: WaxOutlook, choice: WidgetWaxChoice,
    placeName: String, shared: SharedAppState
  ) {
    let ahead = outlook.from(hour.date).first(WaxOutlook.dayHours)

    func pick(_ domain: WaxDomain) -> DomainPick {
      let products = shared.visibleProducts(in: domain)
      // The app's own rule, closest-match fallback included, so the widget
      // never shows a blank where the app shows a wax.
      let pick = WaxRecommender.pick(products: products, conditions: hour.conditions)
      return DomainPick(
        domain: domain, top: pick.top,
        alternatives: pick.alternatives.map(\.product), preparation: pick.preparation,
        stretches: ahead.stretches(products: products), verdict: ahead.verdict(products: products))
    }

    self.init(
      date: hour.date, state: .ready, choice: choice, preferredDomain: shared.activeDomain,
      placeName: placeName, temperatureC: hour.conditions.temperatureC,
      snowType: hour.conditions.snowType, usesFahrenheit: shared.usesFahrenheit,
      grip: pick(.grip), glide: pick(.glide), hours: ahead.hours.count > 1 ? ahead.hours : [])
  }

  /// A plausible winter morning that turns milder, for the gallery and
  /// placeholders.
  static func sample(choice: WidgetWaxChoice) -> WaxEntry {
    let morning = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: .now) ?? .now
    let temperatures = [-8, -7, -6, -5, -3, -2, -2, -3, -5, -6, -7, -8]
    let outlook = WaxOutlook(
      hours: temperatures.enumerated().map { index, temperature in
        OutlookHour(
          date: morning.addingTimeInterval(Double(index) * 3600),
          conditions: WaxConditions(temperatureC: temperature, snowType: .fineGrained))
      })
    var shared = SharedAppState.initial
    shared.usesFahrenheit = TemperaturePreference.currentUnit() == .fahrenheit
    return WaxEntry(
      hour: outlook.hours[0], outlook: outlook, choice: choice, placeName: "Holmenkollen", shared: shared)
  }
}
