//
//  MainView.swift
//  waxappv2
//

import CoreLocation
import SwiftUI
import TipKit
import WeatherKit

#if canImport(UIKit)
  import UIKit
#endif

// MARK: - TipKit

struct GanttScrollTip: Tip {
  var title: Text {
    Text("Adjust Temperature", comment: "Tip title for Gantt scroll")
  }

  var message: Text? {
    Text(
      "Scroll horizontally to adjust the temperature and see different wax recommendations.",
      comment: "Tip message for Gantt scroll")
  }

  var image: Image? {
    Image(systemName: "hand.draw")
  }
}

// MARK: - Layout

private enum LayoutConstants {
  static let heroHeight: CGFloat = 306
  /// iPad: a taller hero, and a column that doesn't stretch edge to edge.
  static let regularHeroHeight: CGFloat = 420
  static let regularContentWidth: CGFloat = 760
  static let companionRowHeight: CGFloat = 58
  /// From this width the pick and its companions sit side by side: iPad,
  /// an unfolded iPhone Duo, or a wide window in Stage Manager.
  static let wideLayoutMinWidth: CGFloat = 700
  static let wideHeroHeight: CGFloat = 380
  static let wideContentWidth: CGFloat = 1100
}

// MARK: - MainView

struct MainView: View {
  @Environment(RecommendationStore.self) private var recStore
  @Environment(LocationStore.self) private var locStore
  @Environment(WeatherStore.self) private var weatherStore
  @Environment(WaxSelectionStore.self) private var waxStore
  @Environment(StoreManager.self) private var storeManager
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @AppStorage(TemperaturePreference.defaultsKey) private var temperatureUnitRaw: String = ""

  /// The wax whose detail sheet is showing. Owned by `ContentView`, so a
  /// widget's deep link can open it too.
  @Binding var detailProduct: WaxProduct?

  // MARK: UI State

  @State private var showMapSelection = false
  @State private var showLocationPermissionAlert = false
  @State private var showWeatherErrorAlert = false
  @State private var showPaywall = false
  @State private var showWaxLibrary = false
  @State private var showSettings = false
  /// The guide on show, with the plan as it was when it was opened.
  @State private var prepPlan: PrepPlan?
  @State private var isUserInitiatedLocationRequest = false

  /// Width the page is laid out in. Measured rather than read from the
  /// size class, so a narrow iPad split view or a folded Duo gets the
  /// single column and the layout follows the window as it resizes.
  @State private var availableSize: CGSize = .zero
  /// Horizontal safe-area insets (non-zero on iPhone Duo's trailing rail),
  /// used to keep horizontal scrollers cleanly inside the safe column.
  @State private var horizontalSafeArea: (leading: CGFloat, trailing: CGFloat) = (0, 0)
  /// Set when finding the location and weather has taken long enough that
  /// the screen should stop waiting and show what it has.
  @State private var loadingTimedOut = false
  /// False once the pick has scrolled out of sight; the bar stands in.
  @State private var isHeroVisible = true

  private static let topID = "top"
  private static let adjustID = "adjust"

  private var conditionsText: ConditionsText {
    ConditionsText(recStore: recStore, hasWeather: weatherStore.hasLoadedWeather, unitRaw: temperatureUnitRaw)
  }

  @Namespace private var glassNamespace

  private let scrollTip = GanttScrollTip()

  init(detailProduct: Binding<WaxProduct?> = .constant(nil)) {
    _detailProduct = detailProduct
  }

  // MARK: Derived

  private var shouldShowPurchaseButton: Bool {
    storeManager.isInitialized && !storeManager.hasAccess
  }

  private var showAttribution: Bool {
    // The coming hours are on screen whatever the chart is set to, so the
    // credit is too; it leaving also made the page jump mid-drag.
    weatherStore.hasLoadedWeather
  }

  private var isWide: Bool {
    availableSize.width >= LayoutConstants.wideLayoutMinWidth
  }

  /// The hero shares the screen with the chart, so on a short window (an
  /// unfolded Duo held sideways, iPad split view) it gives up height
  /// rather than pushing the chart out of sight.
  private func heroHeight(
    preferred: CGFloat,
    share: CGFloat,
    minimum: CGFloat = LayoutConstants.heroHeight * 0.85
  ) -> CGFloat {
    guard availableSize.height > 0 else { return preferred }
    return min(preferred, max(minimum, availableSize.height * share))
  }

  private func showDetail(_ product: WaxProduct) {
    detailProduct = product
  }

  /// What the app is waiting for, while it waits.
  fileprivate enum LoadingStep {
    case locating, fetchingWeather

    var message: LocalizedStringKey {
      switch self {
      case .locating: return "Finding your location…"
      case .fetchingWeather: return "Getting the latest weather…"
      }
    }
  }

  fileprivate var loadingStep: LoadingStep? {
    guard !DemoMode.isEnabled else { return nil }
    if weatherStore.isFetching { return .fetchingWeather }
    if locStore.locationStatus == .searching { return .locating }
    // The position is known and its weather task is about to start.
    if locStore.location != nil, !weatherStore.hasLoadedWeather, weatherStore.fetchError == nil {
      return .fetchingWeather
    }
    return nil
  }

  /// Nothing real to recommend from yet: the first load is under way and
  /// there is no earlier weather to show in the meantime. The hero then
  /// says what it is waiting for instead of advising for a placeholder
  /// temperature.
  private var isAwaitingFirstConditions: Bool {
    loadingStep != nil && !weatherStore.hasLoadedOnce && !recStore.isUsingCachedConditions
      && !loadingTimedOut
  }

  private var tintColor: Color {
    guard let top = recStore.topPick else { return .accentColor }
    return Color(hex: top.product.backgroundColor) ?? .accentColor
  }

  // MARK: Body

  var body: some View {
    NavigationStack {
      content
        .navigationTitle(locStore.location?.placeName ?? String(localized: "GetGrip"))
        #if os(iOS)
          .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { toolbarContent }
        .navigationDestination(isPresented: $showWaxLibrary) {
          WaxSelectionView()
        }
        .sheet(isPresented: $showMapSelection) { MapSelectView() }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .sheet(isPresented: $showSettings) { AboutView() }
        .sheet(item: $prepPlan) { PrepGuideView(plan: $0, includesGlide: recStore.activeDomain == .glide) }
        .onChange(of: AppRoute.shared.pending, initial: true) { _, _ in followRoute() }
        .onChange(of: recStore.topPick?.id) { _, _ in followRoute() }
        .onChange(of: storeManager.hasAccess) { _, _ in followRoute() }
        .onChange(of: isAwaitingFirstConditions) { _, _ in followRoute() }
        .sheet(item: $detailProduct) { product in
          WaxDetailView(product: product)
        }
        // Keyed on the fix, not the location value: the place name arrives
        // after the coordinates and must not fetch the weather again.
        .task(id: locStore.fixID) {
          guard locStore.location != nil else { return }
          weatherStore.reset()
          let didLoad = await weatherStore.fetchWeather()
          if didLoad {
            // Demo mode pins temperature and snow type for reproducible
            // screenshots, so the weather must not overwrite them.
            if !DemoMode.isEnabled { recStore.syncFromWeather() }
          } else if weatherStore.fetchError != nil {
            showWeatherErrorAlert = true
          }
        }
        .onChange(of: waxStore.selectedSeriesIDs) { _, _ in
          recStore.reconcileSnowType()
        }
        .task {
          guard DemoMode.isEnabled, let snowType = DemoMode.laterSnowType else { return }
          try? await Task.sleep(for: .seconds(3))
          recStore.effectiveSnowType = snowType
        }
        .task {
          guard DemoMode.isEnabled, DemoMode.screen != nil else { return }
          // Let the root view settle; a destination set during the first
          // layout pass is dropped.
          try? await Task.sleep(for: .milliseconds(1500))
          switch DemoMode.screen {
          case "library": showWaxLibrary = true
          case "map": showMapSelection = true
          case "prep": openPrepGuide()
          default: break
          }
        }
        .onChange(of: locStore.authorizationStatus, handleAuthorizationChange)
        .onChange(of: locStore.locationStatus, handleLocationStatusChange)
        .alert("Location Permission Denied", isPresented: $showLocationPermissionAlert) {
          locationPermissionAlertActions
        } message: {
          Text(
            "Please enable location services in settings, or select your position manually using the top left map button."
          )
        }
        .alert("Weather Data Unavailable", isPresented: $showWeatherErrorAlert) {
          weatherErrorAlertActions
        } message: {
          Text(
            "We couldn't reach a weather service. You can still set the temperature and snow type by hand below."
          )
        }
    }
  }
}

// MARK: - Content

extension MainView {

  fileprivate var content: some View {
    ZStack {
      backgroundGradient

      ScrollViewReader { scroller in
      ScrollView(.vertical) {
        VStack(spacing: 16) {
          Group {
            if isWide {
              wideTopSection(scroller)
            } else {
              compactTopSection(scroller)
            }
          }
          .id(Self.topID)

          ganttSection

          attributionSection
        }
        .padding(.bottom, 32)
      }
      .scrollEdgeEffectStyle(.soft, for: .top)
      .onGeometryChange(for: CGSize.self) { proxy in
        proxy.size
      } action: { size in
        availableSize = size
      }
      .overlay(alignment: .top) {
        if !isHeroVisible, let top = recStore.topPick {
          PickBar(
            product: top.product, text: conditionsText,
            onShowPick: { withAnimation(.smooth) { scroller.scrollTo(Self.topID, anchor: .top) } },
            onReturn: returnToNow)
            .padding(.horizontal)
            .padding(.top, 4)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
      }
      .animation(.smooth(duration: 0.3), value: isHeroVisible)
      }
    }
    .onGeometryChange(for: EdgeInsets.self) { proxy in
      proxy.safeAreaInsets
    } action: { insets in
      horizontalSafeArea = (insets.leading, insets.trailing)
    }
    .safeAreaInset(edge: .bottom) {
      floatingPurchaseButton
        .padding(.horizontal)
        .padding(.bottom, 10)
    }
    .animation(.smooth(duration: 0.35), value: recStore.activeDomain)
    .animation(.smooth(duration: 0.35), value: recStore.topPick?.id)
    .animation(.smooth(duration: 0.3), value: shouldShowPurchaseButton)
  }

  /// One column: the pick, its companions, then the snow. On a regular
  /// width that is still a single column (a narrow iPad split view), the
  /// pick sits in a readable column while the snow picker uses the width.
  @ViewBuilder
  fileprivate func compactTopSection(_ scroller: ScrollViewProxy) -> some View {
    VStack(spacing: 16) {
      domainPicker
        .padding(.top, 4)

      conditionsPill(scroller)

      updatingBadge

      heroSection
        .frame(
          height: horizontalSizeClass == .regular
            ? heroHeight(preferred: LayoutConstants.regularHeroHeight, share: 0.4)
            : heroHeight(preferred: LayoutConstants.heroHeight, share: 0.36, minimum: 215))

      prepButton

      alternativesSection
    }
    .frame(maxWidth: horizontalSizeClass == .regular ? LayoutConstants.regularContentWidth : .infinity)

    outlookSection
    adjustHeader
    conditionsSection
  }

  /// Two columns for a wide window: the pick on the left; what else works
  /// and the snow beside it, so the chart below stays in view without
  /// scrolling. The right column has the hero's fixed height, so nothing
  /// under it moves as the alternatives change.
  fileprivate var wideHeroHeight: CGFloat {
    heroHeight(preferred: LayoutConstants.wideHeroHeight, share: 0.5)
  }

  fileprivate func wideTopSection(_ scroller: ScrollViewProxy) -> some View {
    VStack(spacing: 16) {
      domainPicker
        .padding(.top, 4)

      conditionsPill(scroller)

      updatingBadge

      HStack(alignment: .top, spacing: 24) {
        VStack(spacing: 12) {
          heroSection
            .frame(maxWidth: .infinity)
            .frame(height: wideHeroHeight)
          prepButton
        }

        VStack(alignment: .leading, spacing: 16) {
          alternativesGrid
          outlookSection
          conditionsSection
          Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(minHeight: wideHeroHeight, alignment: .top)
      }
      .padding(.horizontal)
    }
    .frame(maxWidth: LayoutConstants.wideContentWidth)
  }

  // MARK: Background

  /// A neutral page with a restrained wash of the wax colour behind the hero.
  /// An earlier version tinted the whole screen, which drowned the content
  /// and fought with the product artwork.
  fileprivate var backgroundGradient: some View {
    ZStack(alignment: .top) {
      Color(.systemGroupedBackground)

      LinearGradient(
        stops: [
          .init(color: tintColor.opacity(colorScheme == .dark ? 0.30 : 0.22), location: 0.0),
          .init(color: tintColor.opacity(colorScheme == .dark ? 0.12 : 0.08), location: 0.35),
          .init(color: .clear, location: 0.62),
        ],
        startPoint: .top,
        endPoint: .bottom
      )
    }
    .ignoresSafeArea()
    .animation(.smooth(duration: 0.6), value: tintColor)
  }

  // MARK: Grip / glide picker

  fileprivate var domainPicker: some View {
    // Two adjacent glass capsules fuse into one blob through
    // GlassEffectContainer's proximity merging, which reads as a single
    // malformed shape. One capsule with a sliding selection is both calmer
    // and the standard idiom for a two-way switch.
    HStack(spacing: 0) {
      ForEach(WaxDomain.allCases) { domain in
        let isActive = recStore.activeDomain == domain

        Button {
          withAnimation(.smooth(duration: 0.3)) {
            recStore.activeDomain = domain
            recStore.reconcileSnowType()
          }
        } label: {
          Label {
            Text(domain.title)
          } icon: {
            // A concrete colour: on glass, dynamic `.primary` turns vibrant
            // and a custom shape renders washed-out grey next to the text.
            DomainGlyph(
              domain: domain,
              color: isActive ? tintColor.contrastingTextColor : (colorScheme == .dark ? .white : .black))
          }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isActive ? tintColor.contrastingTextColor : Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .background {
          if isActive {
            Capsule()
              .fill(tintColor.gradient)
              .matchedGeometryEffect(id: "domainSelection", in: glassNamespace)
          }
        }
        .accessibilityIdentifier("domain_\(domain.rawValue)")
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
      }
    }
    .padding(4)
    .frame(maxWidth: 300)
    .glassEffect(.regular, in: .capsule)
  }

  // MARK: Hero

  fileprivate var heroSection: some View {
    heroContent
      .onScrollVisibilityChange(threshold: 0.3) { isHeroVisible = $0 }
      .animation(.smooth(duration: 0.3), value: loadingStep == nil)
      .animation(.smooth(duration: 0.3), value: isAwaitingFirstConditions)
  }

  @ViewBuilder
  fileprivate var heroContent: some View {
    if recStore.hasNoVisibleSeries {
      emptyLibraryHero
    } else if isAwaitingFirstConditions, let step = loadingStep {
      loadingHero(step)
        .transition(.opacity)
    } else if let top = recStore.topPick {
      HeaderCanView(
        recommendation: top, preparation: recStore.preparation,
        onShowDetail: showDetail)
        .id(top.id)
        .transition(.blurReplace.combined(with: .scale(0.94)))
    } else {
      outOfRangeHero
    }
  }

  /// Shown in place of the pick until the first conditions arrive.
  fileprivate func loadingHero(_ step: LoadingStep) -> some View {
    VStack(spacing: 14) {
      ProgressView()
        .controlSize(.large)
      Text(step.message)
        .font(.headline)
        .contentTransition(.opacity)
      Button("Choose on map") { showMapSelection = true }
        .buttonStyle(.glass)
        .padding(.top, 4)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .contain)
    .task {
      // Indoors a fix can take a long time; after a while show the chart's
      // own temperature instead of a spinner with no end.
      try? await Task.sleep(for: .seconds(12))
      withAnimation { loadingTimedOut = true }
    }
  }

  /// A quiet status line above the pick while it is being refreshed, so a
  /// recommendation from the last session or the last place isn't mistaken
  /// for the current one. Intentionally non-glass and never overlapping the
  /// container artwork.
  @ViewBuilder
  fileprivate var updatingBadge: some View {
    if let step = loadingStep, !isAwaitingFirstConditions, !recStore.hasNoVisibleSeries {
      HStack(spacing: 6) {
        ProgressView()
          .controlSize(.mini)
        Text(step.message)
      }
      .font(.caption.weight(.medium))
      .foregroundStyle(.secondary)
      .transition(.opacity)
      .accessibilityElement(children: .combine)
    }
  }

  fileprivate var emptyLibraryHero: some View {
    ContentUnavailableView {
      Label("No waxes selected", systemImage: "square.stack.3d.up.slash")
    } description: {
      Text("Turn on at least one series to see recommendations.")
    } actions: {
      Button("Open wax library") { showWaxLibrary = true }
        .buttonStyle(.glassProminent)
    }
  }

  fileprivate var outOfRangeHero: some View {
    let display = TemperatureDisplay(
      unit: TemperatureUnit(rawValue: temperatureUnitRaw) ?? TemperaturePreference.currentUnit())
    let formattedTemp = display.string(fromCelsius: recStore.effectiveTemperature)

    return VStack(spacing: 18) {
      Image(systemName: "thermometer.medium.slash")
        .font(.system(size: 34, weight: .light))
        .foregroundStyle(.secondary)

      Text("Nothing in your library covers \(formattedTemp)")
        .font(.headline)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)

      if let target = recStore.nearestRecommendedTemperature(
        from: recStore.effectiveTemperature)
      {
        let formattedTarget = display.string(fromCelsius: target)
        Button {
          withAnimation(.smooth(duration: 0.35)) {
            recStore.effectiveTemperature = target
          }
        } label: {
          Label(
            "Jump to \(formattedTarget)",
            systemImage: target > recStore.effectiveTemperature
              ? "arrow.right" : "arrow.left"
          )
        }
        .buttonStyle(.glass)
        .accessibilityHint(
          "Moves the temperature scale to the nearest range with recommendations")
      }
    }
  }

  // MARK: Alternatives

  /// The other waxes that cover this temperature, in a row of fixed height
  /// that never appears or vanishes, so nothing below it moves. The base
  /// layer is not an alternative and sits with the pick in the hero.
  fileprivate var alternativesSection: some View {
    let alternatives = recStore.alternatives

    return VStack(alignment: .leading, spacing: 8) {
      SectionHeader("Also works")
        .padding(.top, 8)

      ScrollView(.horizontal) {
        HStack(spacing: 10) {
          ForEach(alternatives) { alternative in
            AlternativeChip(recommendation: alternative) { showDetail(alternative.product) }
          }
          if alternatives.isEmpty {
            Text("Nothing else in your library covers this")
              .font(.footnote)
              .foregroundStyle(.secondary)
              .padding(.vertical, 8)
          }
        }
        .padding(.horizontal)
        .padding(.vertical, 4)
        .animation(.smooth(duration: 0.25), value: alternatives.map(\.id))
      }
      .scrollIndicators(.hidden)
      .frame(height: LayoutConstants.companionRowHeight)
    }
  }

  /// "Also works" for the wide layout: the chips wrap into a grid in the
  /// column beside the hero instead of scrolling sideways.
  fileprivate var alternativesGrid: some View {
    let alternatives = recStore.alternatives

    return VStack(alignment: .leading, spacing: 8) {
      SectionHeader("Also works")
        .padding(.top, 8)

      if alternatives.isEmpty {
        Text("Nothing else in your library covers this")
          .font(.footnote)
          .foregroundStyle(.secondary)
          .padding(.horizontal)
          .padding(.vertical, 8)
      } else {
        FlowLayout(spacing: 10) {
          ForEach(alternatives) { alternative in
            AlternativeChip(recommendation: alternative) { showDetail(alternative.product) }
          }
        }
        .padding(.horizontal)
        .animation(.smooth(duration: 0.25), value: alternatives.map(\.id))
      }
    }
  }

  // MARK: Prep

  /// From "which wax" to "how": the natural next step after the pick.
  @ViewBuilder
  fileprivate var prepButton: some View {
    if !recStore.hasNoVisibleSeries, !isAwaitingFirstConditions, recStore.topPick != nil {
      Button(action: openPrepGuide) {
        Label("How to prep your skis", systemImage: "checklist")
          .font(.subheadline.weight(.semibold))
          .padding(.horizontal, 8)
          .padding(.vertical, 3)
      }
      .buttonStyle(.glass)
      .accessibilityIdentifier("prepButton")
    }
  }

  // MARK: Coming hours

  @ViewBuilder
  fileprivate var outlookSection: some View {
    if recStore.outlook.hours.count > 1, !recStore.hasNoVisibleSeries {
      VStack(alignment: .leading, spacing: 8) {
        HStack(alignment: .firstTextBaseline) {
          SectionHeader("Coming hours")
          Spacer(minLength: 8)
          if let verdict = recStore.outlook.verdict(products: recStore.candidates) {
            Text(verbatim: verdict.text)
              .font(.footnote)
              .foregroundStyle(.secondary)
              .padding(.trailing)
          }
        }
        OutlookStrip()
      }
      .padding(.top, 8)
      .transition(.opacity)
    }
  }

  // MARK: Conditions

  /// Says what the pick below is for, and leads to what decides it.
  @ViewBuilder
  fileprivate func conditionsPill(_ scroller: ScrollViewProxy) -> some View {
    if !recStore.hasNoVisibleSeries, !isAwaitingFirstConditions {
      ConditionsPill(text: conditionsText) {
        withAnimation(.smooth(duration: 0.5)) {
          scroller.scrollTo(Self.adjustID, anchor: UnitPoint(x: 0.5, y: 0.14))
        }
      }
      .animation(.smooth(duration: 0.3), value: conditionsText.line)
    }
  }

  fileprivate func returnToNow() {
    withAnimation(.smooth(duration: 0.35)) { recStore.returnToNow() }
  }

  /// Where the conditions come from, or the way back when they were changed.
  @ViewBuilder
  fileprivate var conditionsSource: some View {
    if conditionsText.canReturn {
      // The bar has its own while it is up.
      if isHeroVisible { ReturnToNowButton(action: returnToNow) }
    } else {
      LocationSourceIndicator(
        isManualOverride: locStore.locationStatus == .manual_override,
        isUsingWeatherData: recStore.isSameAsWeatherKit
      )
    }
  }

  /// Snow and temperature are two halves of one question, so they share a
  /// title that says what moving them does.
  fileprivate var adjustHeader: some View {
    HStack(alignment: .center) {
      Text("Adjust_Title")
        .font(.title3.weight(.semibold))
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: 8)
      conditionsSource
    }
    .frame(minHeight: 32)
    .padding(.horizontal)
    .padding(.top, 14)
    .id(Self.adjustID)
  }

  fileprivate var conditionsSection: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        SectionHeader("Snow")
        Spacer(minLength: 8)
        if isWide {
          conditionsSource
            .padding(.trailing)
        }
      }
      .id(isWide ? Self.adjustID : "snow")

      SnowTypeButtons(store: recStore)
        .frame(height: 46)
        .mask {
          if isWide {
            LinearGradient(
              stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.05),
                .init(color: .black, location: 0.95),
                .init(color: .clear, location: 1),
              ],
              startPoint: .leading,
              endPoint: .trailing
            )
          } else {
            Rectangle()
          }
        }
    }
    .padding(.top, 8)
    .animation(.smooth(duration: 0.3), value: recStore.isSameAsWeatherKit)
  }

  // MARK: Gantt

  fileprivate var ganttSection: some View {
    VStack(alignment: .leading, spacing: 8) {
      SectionHeader("Temperature")

      // The tip used to sit on top of the chart it was describing.
      if !DemoMode.isEnabled {
        TipView(scrollTip, arrowEdge: .bottom)
          .padding(.horizontal)
      }

      Gantt(
        selectedWaxes: recStore.candidates,
        onSelect: showDetail,
        fadesLeadingEdge: horizontalSafeArea.leading > 1,
        fadesTrailingEdge: horizontalSafeArea.trailing > 1
      )
    }
    .padding(.top, 8)
  }

  // MARK: Attribution

  @ViewBuilder
  fileprivate var attributionSection: some View {
    if showAttribution {
      WeatherAttributionView()
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .transition(.opacity)
    }
  }

  // MARK: Purchase

  @ViewBuilder
  fileprivate var floatingPurchaseButton: some View {
    if shouldShowPurchaseButton {
      FloatingPurchaseButton(
        subtitle: storeManager.isEligibleForIntroOffer
          ? String(localized: "Start your 14-day free trial")
          : String(localized: "Unlock full access"),
        actionTitle: storeManager.isEligibleForIntroOffer
          ? String(localized: "Start trial")
          : String(localized: "Subscribe")
      ) {
        showPaywall = true
      }
    }
  }
}

// MARK: - Toolbar

extension MainView {
  @ToolbarContentBuilder
  fileprivate var toolbarContent: some ToolbarContent {
    ToolbarItem(placement: .topBarLeading) {
      Button {
        showMapSelection = true
      } label: {
        Image(systemName: "map")
      }
      .accessibilityIdentifier("mapButton")
      .accessibilityLabel("Choose location on map")
      .tint(
        locStore.locationStatus == .manual_override && recStore.isSameAsWeatherKit
          ? .accentColor : .primary
      )
    }

    ToolbarItem(placement: .topBarTrailing) {
      Button(action: handleLocationButtonTap) {
        Image(systemName: "location.fill")
      }
      .accessibilityIdentifier("locationButton")
      .accessibilityLabel("Use my location")
      .tint(
        recStore.isSameAsWeatherKit && locStore.locationStatus != .manual_override
          ? .accentColor : .primary
      )
    }

    ToolbarSpacer(.fixed, placement: .topBarTrailing)

    ToolbarItem(placement: .topBarTrailing) {
      Button {
        showSettings = true
      } label: {
        Image(systemName: "gearshape")
      }
      .accessibilityIdentifier("settingsButton")
      .accessibilityLabel("Settings")
    }
  }

}

// MARK: - Actions

extension MainView {
  fileprivate func openPrepGuide() {
    prepPlan = recStore.prepPlan
  }

  /// Goes where Siri or a control asked, once there is something to show.
  fileprivate func followRoute() {
    guard storeManager.hasAccess, !waxStore.needsOnboarding, let destination = AppRoute.shared.pending else { return }
    switch destination {
    case .prepGuide:
      guard recStore.topPick != nil, !isAwaitingFirstConditions else { return }
      detailProduct = nil
      openPrepGuide()
    case .wax(let id):
      prepPlan = nil
      detailProduct = WaxCatalog.product(withID: id)
    }
    AppRoute.shared.pending = nil
  }

  fileprivate func handleLocationButtonTap() {
    switch locStore.authorizationStatus {
    case .denied, .restricted:
      showLocationPermissionAlert = true
    case .notDetermined:
      isUserInitiatedLocationRequest = true
      locStore.requestAuthorization()
    case .authorizedWhenInUse, .authorizedAlways:
      isUserInitiatedLocationRequest = true
      if weatherStore.hasLoadedWeather {
        recStore.syncFromWeather()
      }
      locStore.requestLocation()
    @unknown default:
      break
    }
  }

  fileprivate func handleAuthorizationChange(
    _ oldStatus: CLAuthorizationStatus, _ newStatus: CLAuthorizationStatus
  ) {
    guard isUserInitiatedLocationRequest else { return }

    if newStatus == .denied || newStatus == .restricted {
      showLocationPermissionAlert = true
      isUserInitiatedLocationRequest = false
    }
  }

  fileprivate func handleLocationStatusChange(
    _ oldStatus: LocationStatus, _ newStatus: LocationStatus
  ) {
    guard isUserInitiatedLocationRequest else { return }

    switch newStatus {
    case .denied:
      showLocationPermissionAlert = true
      isUserInitiatedLocationRequest = false
    case .active:
      isUserInitiatedLocationRequest = false
    default:
      break
    }
  }
}

// MARK: - Alert Actions

extension MainView {
  @ViewBuilder
  fileprivate var locationPermissionAlertActions: some View {
    Button("Cancel", role: .cancel) {}
    #if canImport(UIKit)
      Button("Settings") {
        if let url = URL(string: UIApplication.openSettingsURLString) {
          UIApplication.shared.open(url)
        }
      }
    #endif
  }

  @ViewBuilder
  fileprivate var weatherErrorAlertActions: some View {
    Button("Set manually") { showWeatherErrorAlert = false }
    Button("Retry") {
      Task {
        if await weatherStore.fetchWeather() {
          recStore.syncFromWeather()
        }
      }
    }
    Button("Cancel", role: .cancel) {}
  }
}

// MARK: - Section header

/// One style for every section label on the page, so the order reads as
/// hero → alternatives → snow → temperature at a glance.
private struct SectionHeader: View {
  let title: LocalizedStringKey

  init(_ title: LocalizedStringKey) { self.title = title }

  var body: some View {
    Text(title)
      .font(.footnote.weight(.semibold))
      .textCase(.uppercase)
      .foregroundStyle(.secondary)
      .padding(.horizontal)
      .accessibilityAddTraits(.isHeader)
  }
}

// MARK: - Flow layout

/// Lays its children out in rows, left to right, wrapping when a row is
/// full: chips that sit at their natural width instead of in grid cells.
private struct FlowLayout: Layout {
  var spacing: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let rows = arrange(subviews, width: proposal.width ?? .infinity)
    let width = rows.map(\.width).max() ?? 0
    let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
    return CGSize(width: width, height: height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var y = bounds.minY
    for row in arrange(subviews, width: bounds.width) {
      var x = bounds.minX
      for index in row.indices {
        let size = subviews[index].sizeThatFits(.unspecified)
        subviews[index].place(
          at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
        x += size.width + spacing
      }
      y += row.height + spacing
    }
  }

  private struct Row {
    var indices: [Int] = []
    var width: CGFloat = 0
    var height: CGFloat = 0
  }

  private func arrange(_ subviews: Subviews, width maxWidth: CGFloat) -> [Row] {
    var rows: [Row] = []
    var current = Row()
    for index in subviews.indices {
      let size = subviews[index].sizeThatFits(.unspecified)
      let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
      if needed > maxWidth, !current.indices.isEmpty {
        rows.append(current)
        current = Row()
      }
      current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
      current.height = max(current.height, size.height)
      current.indices.append(index)
    }
    if !current.indices.isEmpty { rows.append(current) }
    return rows
  }
}

// MARK: - Alternative chip

private struct AlternativeChip: View {
  let recommendation: WaxRecommendation
  /// Opens the wax's detail sheet.
  let action: () -> Void

  private var product: WaxProduct { recommendation.product }

  var body: some View {
    Button(action: action) {
      label
    }
    .buttonStyle(.tactileCard)
    .accessibilityLabel("\(product.name), \(product.brand.displayName)")
    .accessibilityHint("Shows details about this wax")
    .accessibilityIdentifier("alternative_\(product.id)")
  }

  private var label: some View {
    HStack(spacing: 8) {
      WaxIcon(product: product)
        .frame(width: 18, height: 28)

      VStack(alignment: .leading, spacing: 0) {
        Text(product.code)
          .font(.caption.weight(.semibold))
          .foregroundStyle(.primary)
        Text(product.brand.displayName)
          .font(.caption2)
          .foregroundStyle(.secondary)
      }

      Image(systemName: "chevron.right")
        .font(.system(size: 10, weight: .semibold))
        .foregroundStyle(.tertiary)
        .padding(.leading, 2)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 9)
    .background {
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .fill(Color(.secondarySystemGroupedBackground))
        .overlay(
          RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
    }
    .contentShape(.rect(cornerRadius: 14, style: .continuous))
  }
}

// MARK: - WeatherAttributionView

struct WeatherAttributionView: View {
  @Environment(\.colorScheme) private var colorScheme
  @State private var attribution: WeatherAttribution?

  private var logoURL: URL? {
    guard let attribution else { return nil }
    return colorScheme == .dark
      ? attribution.combinedMarkDarkURL : attribution.combinedMarkLightURL
  }

  var body: some View {
    VStack(spacing: 6) {
      if let logoURL {
        AsyncImage(url: logoURL) { image in
          image.resizable().scaledToFit().frame(height: 14)
        } placeholder: {
          appleWeatherFallback
        }
      } else {
        appleWeatherFallback
      }

      Text("Weather data is adjusted for snow conditions")
        .font(.caption2)
        .foregroundStyle(.secondary)

      if let attribution {
        Link(destination: attribution.legalPageURL) {
          HStack(spacing: 4) {
            Text("Other data sources")
            Image(systemName: "arrow.up.right")
          }
          .font(.caption2)
          .foregroundStyle(.secondary)
        }
      }
    }
    .frame(minHeight: 44)
    .task {
      guard attribution == nil else { return }
      attribution = try? await WeatherService.shared.attribution
    }
  }

  private var appleWeatherFallback: some View {
    HStack(spacing: 4) {
      Image(systemName: "apple.logo")
      Text("Weather").fontWeight(.medium)
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
  }
}

// MARK: - Preview

#Preview {
  let app = AppState()
  MainView()
    .environment(app.location)
    .environment(app.weather)
    .environment(app.recommendation)
    .environment(app.waxSelection)
    .environment(app.storeManager)
}
