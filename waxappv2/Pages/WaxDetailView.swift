//
//  WaxDetailView.swift
//  waxappv2
//
//  Everything about one wax: its range for each kind of snow, what it is,
//  and how to put it on. Whether it suits today is the main screen's job;
//  this sheet is reference. Opened from the hero, "Also works", the chart,
//  the library and widgets.
//

import AppIntents
import SwiftUI

struct WaxDetailView: View {
  let product: WaxProduct

  /// Only for marking today's snow and temperature on the ranges; absent
  /// in previews, where the ranges show without them.
  @Environment(RecommendationStore.self) private var recStore: RecommendationStore?
  @Environment(\.dismiss) private var dismiss

  private var series: WaxSeries? { WaxCatalog.series(withID: product.seriesID) }

  /// Note shown directly alongside the container in the header. Falls back to
  /// the series blurb when a product has no per-wax note so the right column
  /// stays balanced next to the illustration without duplicating text below.
  private var headerNote: String? {
    product.notes ?? series?.blurb
  }

  /// Show the series row in the footer card only when it adds information
  /// beyond what the header already displays.
  private var showsSeriesInFooter: Bool {
    product.notes != nil && series != nil
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        header

        RangeSection(
          product: product,
          currentSnowType: recStore?.effectiveSnowType,
          currentTemperature: recStore?.effectiveTemperature)

        applicationSection
        aboutAndLinkSection
      }
      .padding(.horizontal, 16)
      .padding(.top, 18)
      .padding(.bottom, 24)
    }
    .background(Color(.systemGroupedBackground))
    .overlay(alignment: .topTrailing) {
      Button(role: .close) { dismiss() }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityIdentifier("waxDetailClose")
        .padding(.top, 14)
        .padding(.trailing, 14)
    }
    .presentationDetents([.medium, .large])
    .presentationSizing(.form)
    // Lets "how do I apply this?" mean the wax on screen.
    .userActivity("com.squarewave.waxappv2.viewWax") { activity in
      activity.title = "\(product.brand.displayName) \(product.code)"
      activity.appEntityIdentifier = EntityIdentifier(for: WaxEntity.self, identifier: product.id)
    }
  }

  // MARK: Header

  private var header: some View {
    HStack(alignment: .center, spacing: 14) {
      WaxIcon(product: product)
        .frame(width: 82 * WaxIcon.aspect(for: product), height: 82)
        .shadow(color: .black.opacity(0.16), radius: 6, y: 3)
        .frame(minWidth: 52)
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 3) {
        VStack(alignment: .leading, spacing: 2) {
          Text(product.name)
            .font(.title2.weight(.bold))
            .fixedSize(horizontal: false, vertical: true)

          Text(verbatim: [product.code, product.kindDisplay, product.brand.displayName].joined(separator: " · "))
            .font(.footnote.weight(.medium))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.trailing, 42)

        if let headerNote {
          Text(headerNote)
            .font(.subheadline)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 3)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
    }
    .padding(.horizontal, 2)
    .padding(.bottom, 6)
  }

  // MARK: How to apply

  private var applicationSection: some View {
    DetailSection("How to apply") {
      let steps = ApplicationGuide.steps(for: product.kind)
      ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
        if index > 0 {
          Divider().padding(.leading, 14)
        }
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Text(verbatim: "\(index + 1)")
            .font(.subheadline.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(minWidth: 14, alignment: .leading)
            .accessibilityHidden(true)
          Text(step)
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
      }
    }
  }

  // MARK: Series & Brand

  private var aboutAndLinkSection: some View {
    DetailSection(showsSeriesInFooter ? "About" : nil) {
      if showsSeriesInFooter, let series {
        VStack(alignment: .leading, spacing: 2) {
          Text(series.name)
            .font(.subheadline.weight(.medium))
          Text(series.blurb)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)

        Divider().padding(.leading, 14)
      }

      Link(destination: product.brand.websiteURL) {
        HStack {
          Text("Visit \(product.brand.displayName)")
            .font(.subheadline)
          Spacer()
          Image(systemName: "arrow.up.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
      }
    }
  }
}

// MARK: - Section card

/// Compact grouped card matching iOS inset-grouped lists without their tall
/// default inter-section margins.
private struct DetailSection<Content: View>: View {
  let title: LocalizedStringKey?
  @ViewBuilder let content: Content

  init(_ title: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let title {
        Text(title)
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.secondary)
          .padding(.leading, 12)
          .accessibilityAddTraits(.isHeader)
      }

      VStack(alignment: .leading, spacing: 0) {
        content
      }
      .background(
        Color(.secondarySystemGroupedBackground),
        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
  }
}

// MARK: - Ranges

/// The wax's published range for each kind of snow it's made for, drawn on
/// one scale so the rows compare at a glance. A glide wax has a single
/// band, shown once with the snow it suits best and least.
private struct RangeSection: View {
  let product: WaxProduct
  let currentSnowType: SnowType?
  let currentTemperature: Int?

  /// Glide wax publishes one band for all snow.
  private var isSingleBand: Bool { product.ranges.isEmpty && product.band != nil }

  /// Snow types the wax has a range for; the others would be empty rows.
  private var coveredSnowTypes: [SnowType] {
    SnowType.allCases.filter { !product.ranges(for: $0).isEmpty }
  }

  /// The scale every row is drawn on: the wax's own span plus a margin,
  /// stretched to include the current temperature.
  private var scale: ClosedRange<Double> {
    var lo = Double(product.minValue)
    var hi = Double(product.maxValue)
    if let currentTemperature {
      lo = min(lo, Double(currentTemperature))
      hi = max(hi, Double(currentTemperature))
    }
    lo -= 2
    hi += 2
    if hi - lo < 12 {
      let pad = (12 - (hi - lo)) / 2
      lo -= pad
      hi += pad
    }
    return lo...hi
  }

  var body: some View {
    DetailSection("Temperature range") {
      if isSingleBand, let band = product.band {
        let bestSnow = SnowType.allCases.filter { product.affinity(for: $0) > 1.0 }
        let lessSnow = SnowType.allCases.filter { product.affinity(for: $0) < 1.0 }

        RangeRow(
          title: String(localized: "Same range for all snow"), ranges: [band], scale: scale,
          marker: currentTemperature.map(Double.init), isCurrent: false)

        if !bestSnow.isEmpty {
          Divider().padding(.leading, 14)
          affinityRow("Best on", snow: bestSnow)
        }
        if !lessSnow.isEmpty {
          Divider().padding(.leading, 14)
          affinityRow("Less suited for", snow: lessSnow)
        }
      } else {
        ForEach(Array(coveredSnowTypes.enumerated()), id: \.element.id) { index, snowType in
          if index > 0 {
            Divider().padding(.leading, 14)
          }
          let isCurrent = snowType == currentSnowType
          RangeRow(
            title: snowType.title, ranges: product.ranges(for: snowType), scale: scale,
            marker: isCurrent ? currentTemperature.map(Double.init) : nil, isCurrent: isCurrent)
        }
      }
    }
  }

  private func affinityRow(_ title: LocalizedStringKey, snow: [SnowType]) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title)
        .font(.subheadline.weight(.medium))
      Text(Self.sentenceList(snow))
        .font(.footnote)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 14)
    .padding(.vertical, 9)
    .accessibilityElement(children: .combine)
  }

  /// "New snow, moist new snow and fine-grained": a list read as one
  /// phrase, so only its first word is capitalised.
  private static func sentenceList(_ snow: [SnowType]) -> String {
    let list = snow.map(\.inlineTitle).formatted(.list(type: .and))
    return list.prefix(1).uppercased(with: .current) + list.dropFirst()
  }
}

private struct RangeRow: View {
  let title: String
  let ranges: [TempRangeC]
  let scale: ClosedRange<Double>
  /// The current temperature, drawn as a mark on the row for today's snow.
  let marker: Double?
  /// Today's snow type, which gets a "Current" badge.
  let isCurrent: Bool
  @AppStorage(TemperaturePreference.defaultsKey) private var temperatureUnitRaw: String = ""

  private var rangeText: String {
    guard let first = ranges.first else { return "–" }
    let lo = ranges.reduce(first.min) { min($0, $1.min) }
    let hi = ranges.reduce(first.max) { max($0, $1.max) }
    _ = temperatureUnitRaw
    return Gantt.rangeText(TempRangeC(lo, hi))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(title)
          .font(.subheadline)
        if isCurrent {
          Text("Current")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.fill.tertiary, in: .capsule)
        }
        Spacer(minLength: 8)
        Text(verbatim: rangeText)
          .font(.subheadline)
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }
      track
        .frame(height: 6)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(isCurrent ? Text("\(title), current") : Text(verbatim: title))
    .accessibilityValue(Text(verbatim: rangeText))
  }

  /// A slim track with the range filled in, and the current temperature as
  /// a short vertical mark on today's snow. Every row is drawn the same, so
  /// they compare fairly.
  private var track: some View {
    GeometryReader { proxy in
      let width = proxy.size.width
      let span = scale.upperBound - scale.lowerBound
      let x = { (t: Double) -> Double in (t - scale.lowerBound) / span * width }

      ZStack(alignment: .leading) {
        Capsule()
          .fill(.quaternary)

        ForEach(Array(ranges.enumerated()), id: \.offset) { _, range in
          // Ranges are inclusive whole degrees; draw each one degree wide
          // around its ends so a single-point wax still shows.
          let start = x(Double(range.min) - 0.5)
          let end = x(Double(range.max) + 0.5)
          Capsule()
            .fill(Color.accentColor)
            .frame(width: max(6, end - start))
            .offset(x: start)
        }
      }
      .frame(height: proxy.size.height)
      // An overlay, so the taller mark doesn't thicken the track.
      .overlay(alignment: .leading) {
        if let marker {
          Capsule()
            .fill(Color.primary)
            .frame(width: 2, height: 14)
            .offset(x: x(marker) - 1)
        }
      }
    }
  }
}

// MARK: - Application guide

/// Three short steps per kind of product: what a shop assistant would say
/// over the counter, not the full wax-room procedure.
enum ApplicationGuide {
  static func steps(for kind: WaxKind) -> [String] {
    switch kind {
    case .hardwax:
      return [
        String(localized: "Apply_Hardwax_1"),
        String(localized: "Apply_Hardwax_2"),
        String(localized: "Apply_Hardwax_3"),
      ]
    case .klister:
      return [
        String(localized: "Apply_Klister_1"),
        String(localized: "Apply_Klister_2"),
        String(localized: "Apply_Klister_3"),
      ]
    case .binder:
      return [
        String(localized: "Apply_Binder_1"),
        String(localized: "Apply_Binder_2"),
        String(localized: "Apply_Binder_3"),
      ]
    case .glideHot:
      return [
        String(localized: "Apply_GlideHot_1"),
        String(localized: "Apply_GlideHot_2"),
        String(localized: "Apply_GlideHot_3"),
      ]
    case .glideLiquid:
      return [
        String(localized: "Apply_GlideLiquid_1"),
        String(localized: "Apply_GlideLiquid_2"),
        String(localized: "Apply_GlideLiquid_3"),
      ]
    case .glidePowder:
      return [
        String(localized: "Apply_GlidePowder_1"),
        String(localized: "Apply_GlidePowder_2"),
        String(localized: "Apply_GlidePowder_3"),
      ]
    case .glideBase:
      return [
        String(localized: "Apply_GlideBase_1"),
        String(localized: "Apply_GlideBase_2"),
        String(localized: "Apply_GlideBase_3"),
      ]
    }
  }
}

// MARK: - Brand website

extension WaxBrand {
  /// The manufacturer's own site, for everything the app doesn't cover.
  var websiteURL: URL {
    switch self {
    case .swix: return URL(string: "https://www.swixsport.com")!
    case .rode: return URL(string: "https://www.rodewax.com")!
    }
  }
}

// MARK: - Previews

#Preview("Klister") {
  let app = AppState()
  WaxDetailView(product: WaxCatalog.all.first { $0.kind == .klister }!)
    .environment(app.recommendation)
}

#Preview("Hard wax") {
  let app = AppState()
  WaxDetailView(product: WaxCatalog.all.first { $0.kind == .hardwax }!)
    .environment(app.recommendation)
}

#Preview("Glider") {
  WaxDetailView(product: WaxCatalog.all.first { $0.kind == .glideHot }!)
}
