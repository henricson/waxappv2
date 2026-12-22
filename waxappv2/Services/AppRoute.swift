//
//  AppRoute.swift
//  waxappv2
//
//  Where Siri, a control or a widget asks the app to go. The request is held
//  until the main screen is up to act on it.
//

import AppIntents
import Observation
import SwiftUI

@MainActor
@Observable
final class AppRoute {
  static let shared = AppRoute()

  enum Destination: Equatable {
    case prepGuide
    case wax(id: String)
  }

  var pending: Destination?

  private init() {}
}

/// Whether Siri speaks the app's language. Icelandic, Czech, Polish and
/// Slovak skiers still get the shortcuts, but no tips about asking aloud.
enum SiriAvailability {
  static var speaksAppLanguage: Bool {
    let language = Bundle.main.preferredLocalizations.first?.prefix(2).lowercased() ?? "en"
    return !["is", "cs", "pl", "sk"].contains(language)
  }
}

/// Opens the step-by-step guide, from Siri, the Action button, Control
/// Center or the Lock Screen.
struct OpenPrepGuideIntent: AppIntent {
  static let title: LocalizedStringResource = "How to prep your skis"
  static let description = IntentDescription("Opens the step-by-step guide for today's skis.")
  static let supportedModes: IntentModes = .foreground(.immediate)

  @MainActor
  func perform() async throws -> some IntentResult {
    AppRoute.shared.pending = .prepGuide
    return .result()
  }
}
