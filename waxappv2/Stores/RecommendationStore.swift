import Foundation
import Observation

/// Store that computes and manages wax recommendations.
///
/// `effectiveTemperature` and `effectiveSnowType` are synced from
/// `WeatherStore` after each fetch. The user can change them manually
/// (e.g. by scrolling the Gantt chart or picking a snow type).
@MainActor
@Observable
final class RecommendationStore {

  // MARK: - Dependencies

  private let weatherStore: WeatherStore
  private let waxSelectionStore: WaxSelectionStore
  private let defaults: UserDefaults

  // MARK: - State

  /// Temperature used for recommendations. Set by weather fetch or user scroll.
  var effectiveTemperature: Int = -7

  /// Snow type used for recommendations. Set by weather fetch or user picker.
  var effectiveSnowType: SnowType = .fineGrained

  /// The coming hour being looked at, when one was tapped. Any later change
  /// of temperature or snow by hand leaves it behind.
  private(set) var previewedHour: OutlookHour?

  /// True while the temperature and snow come from the last session's
  /// weather rather than a fetch made now. Cleared by `syncFromWeather()`.
  private(set) var isUsingCachedConditions = false

  /// Grip or glide — which catalogue the main screen is showing.
  var activeDomain: WaxDomain {
    didSet {
      guard activeDomain != oldValue else { return }
      defaults.set(activeDomain.rawValue, forKey: AppConstants.PersistenceKeys.activeDomain)
    }
  }

  // MARK: - Initialization

  init(
    weatherStore: WeatherStore,
    waxSelectionStore: WaxSelectionStore,
    defaults: UserDefaults = .standard
  ) {
    self.weatherStore = weatherStore
    self.waxSelectionStore = waxSelectionStore
    self.defaults = defaults

    let storedDomain = defaults.string(forKey: AppConstants.PersistenceKeys.activeDomain)
    self.activeDomain = storedDomain.flatMap(WaxDomain.init(rawValue:)) ?? .grip
  }

  // MARK: - Conditions

  /// True when effective values still match the latest weather data.
  var isSameAsWeatherKit: Bool {
    effectiveTemperature == Int(weatherStore.currentTemperature.rounded())
      && effectiveSnowType == weatherStore.currentSnowType
  }

  /// The full condition set handed to the recommender. Weather-derived
  /// signals are kept even when the user overrides temperature or snow type,
  /// since they still describe the snowpack they are standing on.
  var conditions: WaxConditions {
    if let hour = activePreview { return hour.conditions }
    return WaxConditions(
      temperatureC: effectiveTemperature,
      snowType: effectiveSnowType,
      relativeHumidity: weatherStore.currentHumidity,
      recentRainMM: weatherStore.recentRainMM,
      recentSnowMM: weatherStore.recentSnowMM,
      isSnowing: weatherStore.isSnowingNow,
      temperatureTrendC: weatherStore.temperatureTrendC
    )
  }

  // MARK: - Coming hours

  /// The tapped hour, while the screen still shows its conditions.
  var activePreview: OutlookHour? {
    guard let hour = previewedHour, hour.conditions.temperatureC == effectiveTemperature,
      hour.conditions.snowType == effectiveSnowType
    else { return nil }
    return hour
  }

  /// Shows what to use at a coming hour.
  func preview(_ hour: OutlookHour) {
    effectiveTemperature = hour.conditions.temperatureC
    effectiveSnowType = hour.conditions.snowType
    previewedHour = hour
  }

  /// Back from a previewed hour to the weather as it is.
  func returnToNow() { syncFromWeather() }

  /// The day ahead, starting now.
  var outlook: WaxOutlook { weatherStore.outlook.first(WaxOutlook.dayHours) }

  /// Which wax of the active domain to use when.
  var stretches: [WaxStretch] { outlook.stretches(products: candidates) }

  /// The prep for the conditions on screen, glide and grip together.
  var prepPlan: PrepPlan {
    PrepPlan(
      conditions: conditions,
      glideProducts: waxSelectionStore.visibleProducts(in: .glide),
      gripProducts: waxSelectionStore.visibleProducts(in: .grip),
      outlook: activePreview.map { outlook.from($0.date) } ?? (isSameAsWeatherKit ? outlook : nil))
  }

  // MARK: - Recommendations

  /// Products visible to the user in the active domain.
  var candidates: [WaxProduct] {
    waxSelectionStore.visibleProducts(in: activeDomain)
  }

  /// Snow types worth offering right now: the ones the user's own waxes
  /// actually carry a range for. Derived from the catalogue rather than a
  /// fixed list, so switching domain or turning a series off immediately
  /// stops offering conditions nothing can answer.
  var availableSnowTypes: [SnowType] {
    // The snow the weather says it is is always offered, even when the
    // library has nothing for it, so the picker never shows no selection.
    let covered = coveredSnowTypes
    return covered.contains(effectiveSnowType)
      ? covered : (covered + [effectiveSnowType]).sorted { $0.rawValue < $1.rawValue }
  }

  /// Snow types at least one visible wax has a range for.
  private var coveredSnowTypes: [SnowType] {
    let products = candidates.filter { !$0.kind.isPreparation }
    guard !products.isEmpty else { return SnowType.allCases }

    let usable = SnowType.allCases.filter { snowType in
      products.contains { !$0.ranges(for: snowType).isEmpty }
    }
    return usable.isEmpty ? SnowType.allCases : usable
  }

  /// Moves the selection onto a snow type that the current library covers.
  /// Called when the domain changes or the library is edited.
  func reconcileSnowType() {
    let available = coveredSnowTypes
    guard !available.contains(effectiveSnowType), let fallback = available.first else { return }

    // Prefer the nearest neighbour by raw value so the jump feels small.
    effectiveSnowType =
      available.min {
        abs($0.rawValue - effectiveSnowType.rawValue)
          < abs($1.rawValue - effectiveSnowType.rawValue)
      } ?? fallback
  }

  /// The recommendation for the active domain — the same one the widgets
  /// work out, so the app and the home screen never disagree.
  var pick: WaxPick {
    WaxRecommender.pick(products: candidates, conditions: conditions)
  }

  /// Ranked recommendations for the active domain, best first. Never empty
  /// while there is any wax: nothing fitting falls back to the closest match.
  var recommended: [WaxRecommendation] { pick.ranked }

  /// The single best pick, used for the hero display and background tint.
  var topPick: WaxRecommendation? { pick.top }

  /// Alternatives worth mentioning under the hero: the other waxes whose
  /// published range covers the current temperature — the same test the
  /// chart draws, so "Also works" never names a wax whose bar stops short.
  var alternatives: [WaxRecommendation] { pick.alternatives }

  /// True when the product's bar on the chart sits under the temperature line.
  func coversCurrentTemperature(_ product: WaxProduct) -> Bool {
    product.combinedRange(for: effectiveSnowType)?.contains(effectiveTemperature) ?? false
  }

  /// Binder or base prep to lay down first.
  var preparation: PreparationAdvice? { pick.preparation }

  /// True when the user has turned off every series in the active domain.
  var hasNoVisibleSeries: Bool {
    !waxSelectionStore.hasAnySeries(in: activeDomain)
  }

  // MARK: - Public Methods

  /// Starts from the conditions the app last saw, when they are recent, so
  /// a recommendation is on screen at launch while fresh weather loads.
  func seedFromCachedConditions(_ cached: SharedConditions?, maxAge: TimeInterval = 3 * 3600) {
    guard let cached, -cached.date.timeIntervalSinceNow < maxAge else { return }
    let conditions = cached.conditions
    effectiveTemperature = conditions.temperatureC
    effectiveSnowType = conditions.snowType
    isUsingCachedConditions = true
  }

  /// Syncs effective values from the latest weather data.
  func syncFromWeather() {
    previewedHour = nil
    isUsingCachedConditions = false
    effectiveTemperature = Int(weatherStore.currentTemperature.rounded())
    effectiveSnowType = weatherStore.currentSnowType
  }

  /// Finds the nearest temperature with a recommendation, for the
  /// "move back into range" button.
  func nearestRecommendedTemperature(from current: Int) -> Int? {
    WaxRecommender.nearestUsefulTemperature(
      from: current,
      products: candidates,
      snowType: effectiveSnowType
    )
  }
}
