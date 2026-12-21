import CoreLocation
import Foundation
import Testing

@testable import waxappv2

// MARK: - Deep links

@Suite("Deep links")
struct DeepLinkTests {

  @Test("WaxDomain round-trips through its app URL")
  func domainRoundTrip() {
    for domain in WaxDomain.allCases {
      #expect(WaxDomain(appURL: domain.appURL) == domain)
    }
  }

  @Test("WaxProduct round-trips through its app URL and sets matching domain")
  func productRoundTrip() throws {
    let samples = [
      WaxCatalog.all.first { $0.brand == .swix && $0.domain == .grip },
      WaxCatalog.all.first { $0.brand == .rode && $0.domain == .grip },
      WaxCatalog.all.first { $0.domain == .glide },
    ].compactMap { $0 }

    #expect(samples.count == 3)
    for product in samples {
      let url = product.appURL
      #expect(WaxProduct(appURL: url) == product)
      #expect(WaxDomain(appURL: url) == product.domain)
    }
  }

  @Test("Invalid or unknown URLs are rejected")
  func invalidURLs() throws {
    let wrongScheme = try #require(URL(string: "https://example.com/open?domain=grip"))
    #expect(WaxDomain(appURL: wrongScheme) == nil)
    #expect(WaxProduct(appURL: wrongScheme) == nil)

    let unknownWax = try #require(URL(string: "getgrip://open?domain=grip&wax=nonexistent"))
    #expect(WaxDomain(appURL: unknownWax) == .grip)
    #expect(WaxProduct(appURL: unknownWax) == nil)

    let missingParams = try #require(URL(string: "getgrip://open"))
    #expect(WaxDomain(appURL: missingParams) == nil)
    #expect(WaxProduct(appURL: missingParams) == nil)
  }
}

// MARK: - Wax details & formatting

@Suite("Wax detail metadata")
@MainActor
struct WaxDetailMetadataTests {

  @Test("Every WaxKind has three non-empty application steps")
  func applicationGuideSteps() {
    let kinds: [WaxKind] = [
      .hardwax, .klister, .binder, .glideHot, .glideLiquid, .glidePowder, .glideBase,
    ]
    for kind in kinds {
      let steps = ApplicationGuide.steps(for: kind)
      #expect(steps.count == 3)
      for step in steps {
        #expect(!step.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
  }

  @Test("Brand websites point to verified HTTPS manufacturer domains")
  func brandWebsiteURLs() {
    #expect(WaxBrand.swix.websiteURL.scheme == "https")
    #expect(WaxBrand.swix.websiteURL.host() == "www.swixsport.com")
    #expect(WaxBrand.rode.websiteURL.scheme == "https")
    #expect(WaxBrand.rode.websiteURL.host() == "www.rodewax.com")
  }

  @Test("Every snow type provides a lowercase inline title")
  func snowTypeInlineTitle() {
    for snow in SnowType.allCases {
      let inline = snow.inlineTitle
      #expect(!inline.isEmpty)
      if let first = inline.first {
        #expect(String(first) == String(first).lowercased())
      }
    }
  }

  @Test("Gantt rangeText uses typographic minus and formats pinpoint ranges")
  func ganttRangeTextFormatting() {
    let range = Gantt.rangeText(TempRangeC(-15, -8))
    #expect(range.contains("\u{2212}"))
    #expect(!range.contains("-"))
    #expect(range.contains("…"))

    let pinpoint = Gantt.rangeText(TempRangeC(0, 0))
    #expect(!pinpoint.contains("…"))
    #expect(pinpoint.hasSuffix("°"))
  }
}

// MARK: - Startup conditions & weather sync

@Suite("Startup conditions")
@MainActor
struct StartupConditionsTests {

  private struct StubWeatherProvider: WeatherProvider {
    let points: [WeatherDataPointModel]
    func data(
      for location: CLLocation,
      in interval: DateInterval,
      granularity: WeatherGranularity
    ) async throws -> [WeatherDataPointModel] {
      points
    }
  }

  private struct StubWeatherFactory: WeatherProviderFactory {
    let points: [WeatherDataPointModel]
    func makeProvider() -> WeatherProvider { StubWeatherProvider(points: points) }
  }

  private func makeStores(temperature: Double = -4.0) -> (LocationStore, WeatherStore, RecommendationStore) {
    let now = Date()
    let point = WeatherDataPointModel(
      start: now.addingTimeInterval(-1800),
      end: now.addingTimeInterval(1800),
      averageAmountOfSnow: 0,
      averageAmountOfRain: 0,
      averageTemperature: temperature,
      relativeHumidity: 0.72
    )
    let locStore = LocationStore()
    let weatherStore = WeatherStore(
      locationStore: locStore,
      weatherProviderFactory: StubWeatherFactory(points: [point])
    )
    let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
    let recStore = RecommendationStore(
      weatherStore: weatherStore,
      waxSelectionStore: WaxSelectionStore(),
      defaults: defaults
    )
    return (locStore, weatherStore, recStore)
  }

  @Test("isSameAsWeatherKit stays false before weather has loaded")
  func notSameBeforeWeatherLoads() {
    let (_, weatherStore, recStore) = makeStores()
    #expect(!weatherStore.hasLoadedWeather)
    // Defaults match (-7 and .fineGrained), but weather has not loaded yet.
    #expect(!recStore.isSameAsWeatherKit)
  }

  @Test("Fresh cached conditions seed the recommendation without claiming live weather")
  func seedsFreshCache() {
    let (_, _, recStore) = makeStores()
    let cached = SharedConditions(
      place: SharedPlace(latitude: 59.96, longitude: 10.67, name: "Holmenkollen"),
      date: Date().addingTimeInterval(-600),
      conditions: WaxConditions(temperatureC: -12, snowType: .newFallen)
    )

    recStore.seedFromCachedConditions(cached)

    #expect(recStore.effectiveTemperature == -12)
    #expect(recStore.effectiveSnowType == .newFallen)
    #expect(recStore.isUsingCachedConditions)
    #expect(!recStore.isSameAsWeatherKit)
  }

  @Test("Stale cached conditions are ignored")
  func ignoresStaleCache() {
    let (_, _, recStore) = makeStores()
    let stale = SharedConditions(
      place: SharedPlace(latitude: 59.96, longitude: 10.67, name: "Holmenkollen"),
      date: Date().addingTimeInterval(-6 * 3600),
      conditions: WaxConditions(temperatureC: 2, snowType: .wetCorn)
    )

    recStore.seedFromCachedConditions(stale, maxAge: 3 * 3600)

    #expect(!recStore.isUsingCachedConditions)
    #expect(recStore.effectiveTemperature == -7)
  }

  @Test("Syncing loaded weather clears cached state and tracks manual overrides")
  func syncsLoadedWeather() async {
    let (locStore, weatherStore, recStore) = makeStores(temperature: -4.0)
    locStore.setManualLocation(AppLocation(lat: 59.96, lon: 10.67, placeName: "Holmenkollen"))

    let cached = SharedConditions(
      place: SharedPlace(latitude: 59.96, longitude: 10.67, name: "Holmenkollen"),
      date: Date().addingTimeInterval(-300),
      conditions: WaxConditions(temperatureC: -12, snowType: .newFallen)
    )
    recStore.seedFromCachedConditions(cached)
    #expect(recStore.isUsingCachedConditions)

    let loaded = await weatherStore.fetchWeather()
    #expect(loaded)
    recStore.syncFromWeather()

    #expect(!recStore.isUsingCachedConditions)
    #expect(recStore.effectiveTemperature == -4)
    #expect(recStore.isSameAsWeatherKit)

    recStore.effectiveTemperature = -10
    #expect(!recStore.isSameAsWeatherKit)
  }

  @Test("LocationStore exits searching state on permanent errors")
  func locationStoreRecoversFromError() async throws {
    let locStore = LocationStore()
    let manager = CLLocationManager()
    locStore.locationStatus = .searching

    // Transient .locationUnknown keeps searching.
    locStore.locationManager(manager, didFailWithError: CLError(.locationUnknown))
    try await Task.sleep(for: .milliseconds(50))
    #expect(locStore.locationStatus == .searching)

    // Non-transient error clears .searching so loading UI never stalls.
    locStore.locationManager(manager, didFailWithError: CLError(.network))
    try await Task.sleep(for: .milliseconds(50))
    #expect(locStore.locationStatus == .idle)
  }
}
