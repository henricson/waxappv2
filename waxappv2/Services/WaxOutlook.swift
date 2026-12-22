//
//  WaxOutlook.swift
//  waxappv2
//
//  The coming hours, seen as waxes. Today's conditions answer "what do I put
//  on?"; this answers the next question, "will it still be right when I'm
//  out there?". Shared by the app, its widgets and Siri.
//

import CoreLocation
import Foundation

/// The conditions at one hour, now or ahead.
nonisolated struct OutlookHour: Sendable, Equatable, Identifiable {
  let date: Date
  let conditions: WaxConditions

  var id: Date { date }
}

/// A run of hours the same wax is the right one for.
nonisolated struct WaxStretch: Sendable, Equatable, Identifiable {
  let product: WaxProduct
  let from: Date
  /// How many hours of the outlook it covers.
  var hours: Int

  var id: Date { from }
}

nonisolated struct WaxOutlook: Sendable, Equatable {
  /// How far ahead a day's skiing is planned.
  static let dayHours = 12
  /// How far ahead weather is fetched: far enough for tomorrow's start.
  static let fetchHours = 36

  /// Now first, then on the hour.
  let hours: [OutlookHour]

  init(hours: [OutlookHour]) {
    self.hours = hours
  }

  /// Works out the conditions hour by hour. Each hour is judged only on the
  /// weather up to then, so the snow ages, thaws and refreezes on the way.
  init(points: [WeatherDataPointModel], now: Date = .now, count: Int = fetchHours) {
    let sorted = points.sorted { $0.start < $1.start }
    let nextHour = Calendar.current.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
    let dates = [now] + (0..<max(0, count - 1)).map { nextHour.addingTimeInterval(Double($0) * 3600) }

    hours = dates.compactMap { date in
      let known = sorted.prefix { $0.start <= date }
      // Past the end of the forecast there is nothing to say.
      guard let last = known.last, date.timeIntervalSince(last.end) <= 3600 else { return nil }
      return WeatherDigest(points: Array(known), now: date).conditions
        .map { OutlookHour(date: date, conditions: $0) }
    }
  }

  var isEmpty: Bool { hours.isEmpty }

  /// The outlook as it stands from a later hour on.
  func from(_ date: Date) -> WaxOutlook {
    WaxOutlook(hours: Array(hours.drop { $0.date < date }))
  }

  func first(_ count: Int) -> WaxOutlook {
    WaxOutlook(hours: Array(hours.prefix(count)))
  }

  /// The hour that contains `date`, or the last one before it.
  func hour(at date: Date) -> OutlookHour? {
    hours.last { $0.date <= date } ?? hours.first
  }

  /// Which wax to use when. A wax that would only win for a single hour is
  /// left out: nobody re-waxes for that.
  func stretches(products: [WaxProduct]) -> [WaxStretch] {
    var result: [WaxStretch] = []
    for hour in hours {
      guard let top = WaxRecommender.pick(products: products, conditions: hour.conditions).top?.product else { continue }
      if result.last?.product == top {
        result[result.count - 1].hours += 1
      } else {
        result.append(WaxStretch(product: top, from: hour.date, hours: 1))
      }
    }

    var merged: [WaxStretch] = []
    for (index, stretch) in result.enumerated() {
      let isBlip = stretch.hours == 1 && index > 0
      if let last = merged.last, isBlip || last.product == stretch.product {
        merged[merged.count - 1].hours += stretch.hours
      } else {
        merged.append(stretch)
      }
    }
    return merged
  }

  /// What happens next to a wax: when another takes over, or how long this
  /// one is good for. Nil when only one hour is known.
  func verdict(products: [WaxProduct]) -> OutlookVerdict? {
    guard hours.count > 1, let last = hours.last else { return nil }
    let stretches = stretches(products: products)
    if stretches.count > 1 {
      return .changes(to: stretches[1].product, at: stretches[1].from)
    }
    return .holds(until: last.date)
  }
}

nonisolated enum OutlookVerdict: Sendable, Equatable {
  case changes(to: WaxProduct, at: Date)
  case holds(until: Date)

  /// "V45 from 14" or "Good until 21".
  var text: String {
    switch self {
    case .changes(let product, let date): return String(localized: "Outlook_Changes \(product.code) \(Self.spokenHour(date))")
    case .holds(let date): return String(localized: "Outlook_Holds \(Self.spokenHour(date))")
    }
  }

  /// An hour inside a sentence. Czech, Slovak and Russian add a unit to a
  /// bare number; everyone else reads it as it is.
  static func spokenHour(_ date: Date) -> String {
    let hour = hour(date)
    guard hour.allSatisfy(\.isNumber) else { return hour }
    switch Bundle.main.preferredLocalizations.first?.prefix(2) {
    case "cs", "sk": return "\(hour) h"
    case "ru": return "\(hour) ч"
    default: return hour
    }
  }

  /// "14" or "2 PM", the way the region writes an hour.
  static func hour(_ date: Date) -> String {
    date.formatted(.dateTime.hour())
  }
}

// MARK: - Loading

/// Fetches the outlook for a place outside the app's own screens: in the
/// widgets and when Siri asks. Falls back to what the app last worked out.
nonisolated enum OutlookLoader {
  struct Result: Sendable {
    var outlook: WaxOutlook
    var usedAppWeather = false
    var error: String?
    /// How many hours of weather came back.
    var pointCount = 0
  }

  /// How old the app's own weather may be and still stand in.
  private static let maxAge: TimeInterval = 6 * 3600

  static func load(for place: SharedPlace, shared: SharedAppState, now: Date = .now) async -> Result {
    let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
    let interval = DateInterval(
      start: now.addingTimeInterval(-10 * 24 * 3600),
      end: now.addingTimeInterval(Double(WaxOutlook.fetchHours) * 3600))
    var result = Result(outlook: WaxOutlook(hours: []))

    do {
      let points = try await WeatherKitWeatherProviderFactory().makeProvider()
        .data(for: location, in: interval, granularity: .hourly)
      result.pointCount = points.count
      result.outlook = WaxOutlook(points: points, now: now)
      if !result.outlook.isEmpty { return result }
      result.error = "WeatherKit returned no usable hours (\(points.count))"
    } catch {
      result.error = String(describing: error)
    }

    func isUsable(_ cached: SharedConditions) -> Bool {
      location.distance(from: CLLocation(latitude: cached.place.latitude, longitude: cached.place.longitude)) < 10_000
    }
    guard let last = shared.lastConditions, isUsable(last), now.timeIntervalSince(last.date) < maxAge else {
      return result
    }
    result.usedAppWeather = true
    let ahead = (shared.lastOutlook ?? [])
      .filter { isUsable($0) && $0.date.addingTimeInterval(3600) > now }
      .map { OutlookHour(date: max($0.date, now), conditions: $0.conditions) }
    result.outlook = WaxOutlook(hours: ahead.isEmpty ? [OutlookHour(date: now, conditions: last.conditions)] : ahead)
    return result
  }
}
