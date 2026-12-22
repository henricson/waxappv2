//
//  WaxIntents.swift
//  waxappv2
//
//  What you can ask Siri: which wax to use, how to prep the skis, and how to
//  put a particular wax on. The answers come from the same recommender,
//  library and weather as the main screen, so they always agree with it.
//

import AppIntents
import SwiftUI

// MARK: - Options

/// When the skis are going to be used.
enum SkiTime: String, AppEnum {
  case now
  case thisAfternoon
  case thisEvening
  case tomorrowMorning

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Time"
  static let caseDisplayRepresentations: [SkiTime: DisplayRepresentation] = [
    .now: "Now",
    .thisAfternoon: "This afternoon",
    .thisEvening: "This evening",
    .tomorrowMorning: "Tomorrow morning",
  ]

  var title: String {
    switch self {
    case .now: return String(localized: "Now")
    case .thisAfternoon: return String(localized: "This afternoon")
    case .thisEvening: return String(localized: "This evening")
    case .tomorrowMorning: return String(localized: "Tomorrow morning")
    }
  }

  /// The moment meant, never earlier than now.
  func date(now: Date = .now, calendar: Calendar = .current) -> Date {
    func at(_ hour: Int, on day: Date) -> Date {
      calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? now
    }
    switch self {
    case .now: return now
    case .thisAfternoon: return max(now, at(14, on: now))
    case .thisEvening: return max(now, at(18, on: now))
    case .tomorrowMorning:
      return at(9, on: calendar.date(byAdding: .day, value: 1, to: now) ?? now)
    }
  }
}

// MARK: - Errors

enum WaxIntentError: Error, CustomLocalizedStringResourceConvertible {
  case noAccess
  case noPlace
  case noWeather
  case noWax

  var localizedStringResource: LocalizedStringResource {
    switch self {
    case .noAccess: return "Siri_NoAccess"
    case .noPlace: return "Siri_NoPlace"
    case .noWeather: return "Siri_NoWeather"
    case .noWax: return "Siri_NoWax"
    }
  }
}

// MARK: - The answer's facts

/// Everything an answer needs, gathered once.
struct WaxBriefing {
  let time: SkiTime
  let place: String
  let hour: OutlookHour
  let grip: WaxPick
  let glide: WaxPick
  let plan: PrepPlan
  let temperature: String
  /// What happens to the grip wax afterwards.
  let verdict: OutlookVerdict?

  static func load(for time: SkiTime) async throws -> WaxBriefing {
    let shared = SharedAppState.load() ?? .initial
    guard shared.hasAccess else { throw WaxIntentError.noAccess }
    guard let place = shared.lastPlace else { throw WaxIntentError.noPlace }

    let date = time.date()
    let outlook = DemoMode.isEnabled
      ? WaxOutlook(points: DemoMode.weatherHistory() + DemoMode.weatherForecast())
      : await OutlookLoader.load(for: place, shared: shared).outlook
    guard let hour = outlook.hour(at: date), date.timeIntervalSince(hour.date) < 2 * 3600 else {
      throw WaxIntentError.noWeather
    }

    let ahead = outlook.from(hour.date).first(WaxOutlook.dayHours)
    let gripProducts = shared.visibleProducts(in: .grip)
    let glideProducts = shared.visibleProducts(in: .glide)
    let grip = WaxRecommender.pick(products: gripProducts, conditions: hour.conditions)
    let glide = WaxRecommender.pick(products: glideProducts, conditions: hour.conditions)
    guard grip.top != nil || glide.top != nil else { throw WaxIntentError.noWax }

    let display = TemperatureDisplay(unit: shared.usesFahrenheit ? .fahrenheit : .celsius)
    return WaxBriefing(
      time: time,
      place: place.name, hour: hour, grip: grip, glide: glide,
      plan: PrepPlan(
        conditions: hour.conditions, glideProducts: glideProducts, gripProducts: gripProducts, outlook: ahead),
      temperature: display.string(fromCelsius: hour.conditions.temperatureC),
      verdict: ahead.verdict(products: gripProducts))
  }

  /// "It's −6°C and fine-grained at Holmenkollen.": always said first, so the
  /// answer is plainly for these conditions.
  fileprivate var conditionsSentence: String {
    let snow = hour.conditions.snowType.inlineTitle
    if time == .now { return String(localized: "Siri_Conditions \(temperature) \(snow) \(place)") }
    return String(localized: "Siri_ConditionsLater \(time.title) \(place) \(temperature) \(snow)")
  }

  /// The wax, or waxes, a prep is about.
  fileprivate func waxSentence(includingGlide: Bool) -> String {
    guard !includingGlide, let grip = grip.top?.product else { return waxSentence }
    return String(localized: "Siri_GripOnly \("\(grip.brand.displayName) \(grip.code)")")
  }

  /// "Swix V45 for grip and Swix PS7 for glide."
  fileprivate var waxSentence: String {
    func name(_ product: WaxProduct) -> String { "\(product.brand.displayName) \(product.code)" }
    switch (grip.top?.product, glide.top?.product) {
    case (let grip?, let glide?): return String(localized: "Siri_GripAndGlide \(name(grip)) \(name(glide))")
    case (let grip?, nil): return String(localized: "Siri_GripOnly \(name(grip))")
    case (nil, let glide?): return String(localized: "Siri_GlideOnly \(name(glide))")
    case (nil, nil): return ""
    }
  }

  /// The base layer and the change ahead, each only when there is one.
  fileprivate var extras: [String] {
    var lines: [String] = []
    if let base = grip.preparation { lines.append(base.title + ".") }
    if case .changes(let next, let date)? = verdict {
      lines.append(String(localized: "PrepStep_Finish_Bring \(next.code) \(OutlookVerdict.spokenHour(date))"))
    }
    return lines
  }
}

// MARK: - Which wax

struct WhichWaxIntent: AppIntent {
  static let title: LocalizedStringResource = "Which Wax to Use"
  static let description = IntentDescription("Tells you the grip and glide wax for the snow where you ski.")
  static let supportedModes: IntentModes = .background

  @Parameter(title: "When", default: .now)
  var time: SkiTime

  static var parameterSummary: some ParameterSummary {
    Summary("Which wax to use \(\.$time)")
  }

  init() {}
  init(time: SkiTime) { self.time = time }

  @MainActor
  func perform() async throws -> some IntentResult & ReturnsValue<WaxEntity?> & ProvidesDialog & ShowsSnippetView {
    let briefing = try await WaxBriefing.load(for: time)
    let spoken = ([briefing.conditionsSentence, briefing.waxSentence] + briefing.extras).joined(separator: " ")
    return .result(
      value: (briefing.grip.top ?? briefing.glide.top).map { WaxEntity($0.product) },
      dialog: IntentDialog(full: "\(spoken)", supporting: "\(briefing.waxSentence)"),
      view: WaxAnswerSnippet(briefing: briefing))
  }
}

// MARK: - How to prep

struct PrepareSkisIntent: AppIntent {
  static let title: LocalizedStringResource = "How to Prep My Skis"
  static let description = IntentDescription("Takes you through today's prep, step by step.")
  static let supportedModes: IntentModes = .background

  @Parameter(title: "When", default: .now)
  var time: SkiTime

  /// Off unless asked for: most days only the grip is redone.
  @Parameter(title: "Redo the glide too", default: false)
  var includesGlide: Bool

  static var parameterSummary: some ParameterSummary {
    Summary("How to prep my skis \(\.$time)") {
      \.$includesGlide
    }
  }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetIntent {
    let briefing = try await WaxBriefing.load(for: time)
    // Spoken, a step is its wax and where it goes; the how is on the card.
    let withGlide = includesGlide || briefing.plan.grip == nil
    let steps = briefing.plan.steps(includingGlide: withGlide)
    var spoken = steps.enumerated().map { index, step in
      String(localized: "Siri_Step \(index + 1) \(step.title) \(step.summary)")
    }
    // First what it is like and what to use, then how.
    spoken.insert(briefing.waxSentence(includingGlide: withGlide), at: 0)
    spoken.insert(briefing.conditionsSentence, at: 0)
    let glideNote = withGlide ? nil : briefing.plan.glide.map { String(localized: "Prep_GlideToo \($0.code)") }
    if let glideNote { spoken.append(glideNote) }
    PrepSession.shared.start(briefing, includesGlide: withGlide)
    return .result(
      dialog: IntentDialog(full: "\(spoken.joined(separator: " "))", supporting: "\(briefing.conditionsSentence) \(briefing.waxSentence(includingGlide: withGlide))"),
      snippetIntent: PrepSnippetIntent())
  }
}

/// The prep under way on Siri's card: which steps are ticked, and whether
/// the glide is part of it. Kept here so a tap redraws the card without
/// asking for the weather again, or changing the wax halfway.
@MainActor
final class PrepSession {
  static let shared = PrepSession()

  private(set) var briefing: WaxBriefing?
  private(set) var includesGlide = false
  private(set) var done: Set<String> = []

  func start(_ briefing: WaxBriefing, includesGlide: Bool) {
    self.briefing = briefing
    self.includesGlide = includesGlide
    done = []
  }

  func toggle(_ step: String) {
    if done.remove(step) == nil { done.insert(step) }
  }
}

/// The card itself. Only reads, since the system redraws it at will.
struct PrepSnippetIntent: SnippetIntent {
  static let title: LocalizedStringResource = "How to Prep My Skis"
  static let isDiscoverable = false

  @MainActor
  func perform() async throws -> some IntentResult & ShowsSnippetView {
    let session = PrepSession.shared
    // Gone when the app was restarted under a card still on screen.
    let briefing: WaxBriefing
    if let current = session.briefing { briefing = current } else { briefing = try await WaxBriefing.load(for: .now) }
    return .result(
      view: PrepSnippet(briefing: briefing, includesGlide: session.includesGlide, done: session.done))
  }
}

struct TogglePrepStepIntent: AppIntent {
  static let title: LocalizedStringResource = "Tick Off a Step"
  static let isDiscoverable = false

  @Parameter(title: "Name")
  var step: String

  init() {}
  init(step: String) { self.step = step }

  @MainActor
  func perform() async throws -> some IntentResult {
    PrepSession.shared.toggle(step)
    return .result()
  }
}

// MARK: - How to apply one wax

struct ApplyWaxIntent: AppIntent {
  static let title: LocalizedStringResource = "How to Apply a Wax"
  static let description = IntentDescription("Explains how to put a wax on, step by step.")
  static let supportedModes: IntentModes = .background

  @Parameter(title: "Wax")
  var wax: WaxEntity

  static var parameterSummary: some ParameterSummary {
    Summary("How to apply \(\.$wax)")
  }

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
    guard let product = wax.product else { throw WaxIntentError.noWax }
    let steps = ApplicationGuide.steps(for: product.kind)
    return .result(
      dialog: IntentDialog(full: "\(steps.joined(separator: " "))", supporting: "\(wax.name)"),
      view: ApplySnippet(product: product, steps: steps))
  }
}

// MARK: - Open a wax

/// Follows Apple's own shape for "open this", so Apple Intelligence can use it
/// for any wax it finds. The other published shapes (mail, calendar and so
/// on) describe different jobs than waxing skis.
@AppIntent(schema: .system.open)
struct OpenWaxIntent {
  static let title: LocalizedStringResource = "Open Wax"
  static let supportedModes: IntentModes = .foreground(.immediate)

  @Parameter(title: "Wax")
  var target: WaxEntity

  @MainActor
  func perform() async throws -> some IntentResult {
    AppRoute.shared.pending = .wax(id: target.id)
    return .result()
  }
}

// MARK: - Phrases

struct GetGripShortcuts: AppShortcutsProvider {
  static let shortcutTileColor: ShortcutTileColor = .blue

  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: WhichWaxIntent(),
      phrases: [
        "Which wax should I use in \(.applicationName)",
        "Ask \(.applicationName) which wax to use",
        "What's the wax of the day in \(.applicationName)",
        "Which \(.applicationName) wax \(\.$time)",
      ],
      shortTitle: "Which Wax", systemImageName: "snowflake")
    AppShortcut(
      intent: PrepareSkisIntent(),
      phrases: [
        "How do I prep my skis with \(.applicationName)",
        "Ask \(.applicationName) how to prep my skis",
        "How do I wax my skis with \(.applicationName)",
      ],
      shortTitle: "How to Prep", systemImageName: "checklist")
    AppShortcut(
      intent: ApplyWaxIntent(),
      phrases: [
        "How do I apply \(\.$wax) with \(.applicationName)",
        "Ask \(.applicationName) how to apply \(\.$wax)",
      ],
      shortTitle: "How to Apply", systemImageName: "hand.point.up.left")
    AppShortcut(
      intent: OpenPrepGuideIntent(),
      phrases: [
        "Open the prep guide in \(.applicationName)",
        "Start prepping in \(.applicationName)",
      ],
      shortTitle: "Prep Guide", systemImageName: "list.number")
  }
}
