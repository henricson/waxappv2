//
//  RegionalWaxKit.swift
//  waxappv2
//
//  The wax lines a new install starts with, chosen for where the skier is.
//
//  Swix is the market leader in every country the app is localised for, so
//  every kit is built on its everyday lines: V hard wax, the universal and
//  KX klisters (giving full coverage from -25 °C powder through frozen crust
//  to +15 °C spring slush), and PS glide. Norway and Italy add Rode's P hard
//  waxes — Rode is Italian and is stocked next to Swix in most shops in both
//  markets. Elsewhere Rode is a specialist's brand and is left for the skier
//  to switch on.
//
//  Pro lines (VP, KN, HS, TS…) are never on by default: they are race-day
//  products and would crowd an everyday skier's recommendations.
//

import Foundation

nonisolated enum RegionalWaxKit {
  enum Region: String, CaseIterable, Sendable {
    case norway, sweden, finland, iceland, italy
    case germany, austria, switzerland, france
    case czechia, poland, slovakia, russia
    case canada, japan, international

    init(regionCode: String?) {
      switch regionCode?.uppercased() {
      case "NO", "SJ": self = .norway
      case "SE": self = .sweden
      case "FI", "AX": self = .finland
      case "IS": self = .iceland
      case "IT": self = .italy
      case "DE": self = .germany
      case "AT": self = .austria
      case "CH": self = .switzerland
      case "FR": self = .france
      case "CZ": self = .czechia
      case "PL": self = .poland
      case "SK": self = .slovakia
      case "RU": self = .russia
      case "CA": self = .canada
      case "JP": self = .japan
      default: self = .international
      }
    }

    static var current: Region {
      Region(regionCode: Locale.current.region?.identifier)
    }
  }

  private static let swixEveryday: Set<String> = ["swix.V", "swix.K", "swix.KX", "swix.PS"]

  static func seriesIDs(for region: Region) -> Set<String> {
    switch region {
    case .norway, .italy:
      return swixEveryday.union(["rode.P"])
    case .sweden, .finland, .iceland,
      .germany, .austria, .switzerland, .france,
      .czechia, .poland, .slovakia, .russia,
      .canada, .japan, .international:
      return swixEveryday
    }
  }

  static var currentSeriesIDs: Set<String> { seriesIDs(for: .current) }

  /// The country the kit was chosen for, in the user's language, or nil when
  /// the international kit applies (including US, where "Everyday lines" reads
  /// more cleanly than "Popular in United States").
  static func countryName(for region: Region, locale: Locale = .current) -> String? {
    let code: String
    switch region {
    case .norway: code = "NO"
    case .sweden: code = "SE"
    case .finland: code = "FI"
    case .iceland: code = "IS"
    case .italy: code = "IT"
    case .germany: code = "DE"
    case .austria: code = "AT"
    case .switzerland: code = "CH"
    case .france: code = "FR"
    case .czechia: code = "CZ"
    case .poland: code = "PL"
    case .slovakia: code = "SK"
    case .russia: code = "RU"
    case .canada: code = "CA"
    case .japan: code = "JP"
    case .international: return nil
    }
    return locale.localizedString(forRegionCode: code)
  }
}
