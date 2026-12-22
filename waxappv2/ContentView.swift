//
//  ContentView.swift
//  waxappv2
//

import CoreLocation
import AppIntents
import SwiftUI

struct ContentView: View {

  @Environment(StoreManager.self) private var storeManager
  @Environment(LocationStore.self) private var locStore
  @Environment(WaxSelectionStore.self) private var waxStore
  @Environment(RecommendationStore.self) private var recStore
  @Environment(WeatherStore.self) private var weatherStore
  @Environment(\.scenePhase) private var scenePhase
  @AppStorage(TemperaturePreference.defaultsKey) private var temperatureUnitRaw: String = ""

  @State private var showTrialWarning = false
  /// The wax whose detail sheet is showing, if any. Held here so a widget's
  /// deep link can open it.
  @State private var detailProduct: WaxProduct?

  /// Onboarding ownership lives in `WaxSelectionStore`, because finishing it
  /// is what produces the user's wax selection. Upgraders from a version
  /// without gliders or Rode are flagged for onboarding during migration.
  private var isOnboarding: Bool { waxStore.needsOnboarding }

  /// Paywall shows once onboarding is done and the user has no access.
  private var shouldShowPaywall: Bool {
    !isOnboarding && !storeManager.hasAccess && storeManager.isInitialized
  }

  private var isReadyForContent: Bool {
    !isOnboarding && storeManager.hasAccess
  }

  private var onboardingBinding: Binding<Bool> {
    Binding(
      get: { isOnboarding },
      set: { if !$0 { waxStore.markOnboardingComplete() } }
    )
  }

  var body: some View {
    // One root screen. Settings opens from its toolbar; a second tab just
    // for settings duplicated that button and covered the chart.
    MainView(detailProduct: $detailProduct)
    .onAppear {
      startConditionsEarly()
      Task { await storeManager.refreshAll() }
      // Siri only knows waxes by name once it has been told them.
      GetGripShortcuts.updateAppShortcutParameters()
      Task(priority: .background) { await WaxSpotlight.indexIfNeeded() }
      publishWidgetState()
    }
    .onChange(of: scenePhase) { _, newPhase in
      if newPhase == .active {
        Task { await storeManager.refreshAll(force: true) }
      }
      if newPhase == .background { publishWidgetState() }
    }
    // Keep the widgets' copy of the library, access and place current.
    .onChange(of: widgetInputs) { _, _ in publishWidgetState() }
    .onOpenURL { url in
      guard let domain = WaxDomain(appURL: url) else { return }
      recStore.activeDomain = domain
      recStore.reconcileSnowType()
      // A widget tap on a particular wax opens its detail; a tap on the
      // widget as a whole lands on the main screen.
      detailProduct = WaxProduct(appURL: url)
    }
    .onChange(of: isReadyForContent) { wasReady, isNowReady in
      if !wasReady && isNowReady {
        enableLocationServices()
      }
    }
    .onChange(of: storeManager.accessState) { _, newStatus in
      guard storeManager.isInitialized else { return }
      if case .trialActive(let daysLeft) = newStatus, daysLeft > 0, daysLeft <= 4 {
        showTrialWarning = true
      }
    }
    // MARK: Trial ending alert
    .alert("Trial Ending Soon", isPresented: $showTrialWarning) {
      Button("OK", role: .cancel) {}
    } message: {
      if let days = storeManager.trialDaysRemaining {
        Text("You have \(days) days left in your free trial.")
      } else {
        Text("Your free trial is ending soon.")
      }
    }
    // MARK: Paywall — non-dismissable when there is no access
    .sheet(isPresented: .constant(shouldShowPaywall)) {
      PaywallView()
        .interactiveDismissDisabled()
    }
    // MARK: Onboarding
    .fullScreenCover(isPresented: onboardingBinding) {
      OnboardingView(isPresented: onboardingBinding)
    }
    #if DEBUG
      .overlay {
        if DemoMode.showsArtCatalogue {
          WaxArtCatalogue(domain: DemoMode.domain, isLarge: DemoMode.artCatalogueIsLarge)
        }
      }
    #endif
  }

  // MARK: - Widgets

  /// Everything the widgets read, so one `onChange` covers it.
  private var widgetInputs: [String] {
    [
      waxStore.selectedSeriesIDs.sorted().joined(separator: ","),
      waxStore.hiddenProductIDs.sorted().joined(separator: ","),
      "\(storeManager.isInitialized)-\(storeManager.hasAccess)",
      locStore.location.map { "\($0.lat),\($0.lon),\($0.placeName ?? "")" } ?? "",
      recStore.activeDomain.rawValue,
      temperatureUnitRaw,
      "\(weatherStore.hasLoadedWeather)-\(weatherStore.weatherDataPoints.last?.end.timeIntervalSince1970 ?? 0)",
    ]
  }

  private func publishWidgetState() {
    WidgetBridge.publish(
      selection: waxStore, storeManager: storeManager,
      location: locStore, recommendation: recStore, weather: weatherStore)
  }

  // MARK: - Launch

  /// Gets a recommendation on screen as early as possible. The last
  /// session's weather is shown at once while fresh weather loads, and a
  /// returning user's location is requested straight away rather than
  /// after StoreKit has confirmed access, which can take seconds. Nothing
  /// here prompts: permission is only asked for once onboarding is done.
  private func startConditionsEarly() {
    guard !DemoMode.isEnabled, !isOnboarding else { return }
    if !weatherStore.hasLoadedOnce {
      recStore.seedFromCachedConditions(SharedAppState.load()?.lastConditions)
    }
    switch locStore.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways:
      if locStore.location == nil { enableLocationServices() }
    default:
      break
    }
  }

  // MARK: - Location Services

  private func enableLocationServices() {
    locStore.isLocationRequestEnabled = true

    switch locStore.authorizationStatus {
    case .notDetermined:
      locStore.requestAuthorization()
    case .authorizedWhenInUse, .authorizedAlways:
      // Launch may already have asked; a second fix would fetch the
      // weather twice.
      if locStore.location == nil, locStore.locationStatus != .searching {
        locStore.requestLocation()
      }
    case .denied, .restricted:
      break
    @unknown default:
      break
    }
  }
}

#Preview {
  let app = AppState()

  ContentView()
    .environment(app.location)
    .environment(app.weather)
    .environment(app.waxSelection)
    .environment(app.recommendation)
    .environment(app.storeManager)
}
