//
//  WaxWidgetViews.swift
//  GetGripWidget
//
//  One layout per widget family, all built from the same few pieces so
//  every size reads the same way:
//
//    eyebrow   GRIP / GLIDE, with its glyph flush to the text's edge
//    primary   the wax code, bold — the name printed on the container
//    secondary the wax name
//    next      what the coming hours bring: "V45 from 14", "Good until 21"
//    ribbon    those hours as a strip in the waxes' own colours
//
//  Small shows one wax unless asked for two; medium and large have room for
//  grip and glide, and give a single wax a proper hero with its companions.
//

import SwiftUI
import WidgetKit

struct WaxWidgetView: View {
  let entry: WaxEntry

  @Environment(\.widgetFamily) private var family

  var body: some View {
    content
      .containerBackground(for: .widget) { WaxWidgetBackground(entry: entry) }
      .widgetURL(entry.domains(roomForTwo: false).first.map(\.appURL))
  }

  @ViewBuilder
  private var content: some View {
    if entry.state != .ready {
      WidgetMessage(state: entry.state, family: family)
    } else {
      switch family {
      case .systemSmall: SmallWaxView(entry: entry)
      case .systemMedium: MediumWaxView(entry: entry)
      case .systemLarge: LargeWaxView(entry: entry)
      case .systemExtraLarge: ExtraLargeWaxView(entry: entry)
      // Tall rather than wide: grip above glide, as in the large widget.
      case .systemExtraLargePortrait: LargeWaxView(entry: entry)
      case .accessoryInline: InlineWaxView(entry: entry)
      case .accessoryCircular: CircularWaxView(entry: entry)
      case .accessoryRectangular: RectangularWaxView(entry: entry)
      @unknown default: SmallWaxView(entry: entry)
      }
    }
  }
}

/// A faint wash of the top pick's colour, as behind the app's hero.
struct WaxWidgetBackground: View {
  let entry: WaxEntry

  var body: some View {
    let product = entry.domains(roomForTwo: false).first.flatMap { entry.pick(for: $0)?.top?.product }
    let tint = product.flatMap { Color(hex: $0.backgroundColor) } ?? .accentColor
    ZStack {
      Color(.systemBackground)
      LinearGradient(
        colors: [tint.opacity(0.20), tint.opacity(0.03)],
        startPoint: .top, endPoint: .bottom)
    }
  }
}

// MARK: - Building blocks

/// "GRIP" with its glyph, as a quiet eyebrow above the wax.
///
/// The glyph shapes leave about a fifth of their box empty on each side,
/// so the glyph is drawn in a wider box and framed to its visible width;
/// its left edge then lines up with the text underneath.
private struct DomainLabel: View {
  let domain: WaxDomain

  @ScaledMetric(relativeTo: .caption2) private var glyphSize: CGFloat = 12

  var body: some View {
    // The glyph is framed to its visible width, so this is the real gap.
    HStack(spacing: 5) {
      DomainGlyph(domain: domain, size: glyphSize)
        .frame(width: glyphSize * 0.6)
      Text(domain.title)
        .textCase(.uppercase)
        .kerning(0.4)
    }
    .font(.caption2.weight(.semibold))
    .foregroundStyle(.secondary)
    .lineLimit(1)
    .accessibilityElement(children: .combine)
  }
}

/// Section label inside a widget, styled like the eyebrow.
private struct Eyebrow: View {
  let title: LocalizedStringKey

  var body: some View {
    Text(title)
      .font(.caption2.weight(.semibold))
      .textCase(.uppercase)
      .kerning(0.4)
      .foregroundStyle(.secondary)
      .lineLimit(1)
  }
}

/// Place, then snow and temperature, in one quiet line across the top.
private struct ConditionsLine: View {
  let entry: WaxEntry
  var showsSnow = true
  /// Spell out the snow type where there is room for it.
  var showsSnowName = false

  @Environment(\.widgetFamily) private var family

  var body: some View {
    HStack(spacing: 4) {
      if let place = entry.placeName {
        Text(place)
          .fontWeight(.semibold)
          .lineLimit(1)
      }
      Spacer(minLength: 6)
      if showsSnow, let snow = entry.snowType {
        if showsSnowName {
          Text(snow.shortTitle)
            .lineLimit(1)
        } else {
          Image(systemName: snow.iconName)
            .accessibilityLabel(snow.title)
        }
      }
      if let temperature = family == .systemSmall ? entry.degreesText : entry.temperatureDisplayText {
        Text(temperature)
          .fontWeight(.semibold)
          .monospacedDigit()
          .foregroundStyle(.primary)
          .layoutPriority(1)
      }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
  }
}

/// The answer to "will it hold?": the next wax and when it takes over, led by
/// a dot in its colour, or how long this one is good for.
private struct NextLine: View {
  let verdict: OutlookVerdict?
  var font: Font = .caption

  var body: some View {
    if let verdict {
      HStack(spacing: 5) {
        switch verdict {
        case .changes(let product, _):
          Circle()
            .fill(Color(hex: product.backgroundColor) ?? .accentColor)
            .frame(width: 8, height: 8)
            .widgetAccentable()
        case .holds:
          Image(systemName: "checkmark")
            .font(.system(size: 9, weight: .heavy))
            .foregroundStyle(.secondary)
        }
        Text(verbatim: verdict.text)
          .fontWeight(.medium)
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.65)
      }
      .font(font)
      .accessibilityElement(children: .combine)
    }
  }
}

/// The coming hours as a small table: time and temperature on top, and one
/// ribbon of wax for each domain underneath, on the same scale.
private struct HoursTable: View {
  let entry: WaxEntry
  let domains: [WaxDomain]
  /// Hours between two labels.
  var step = 2
  var ribbonHeight: CGFloat = 18

  var body: some View {
    let labelled = stride(from: 0, to: entry.hours.count, by: step).map { entry.hours[$0] }

    VStack(alignment: .leading, spacing: 5) {
      GeometryReader { proxy in
        let unit = proxy.size.width / CGFloat(max(1, entry.hours.count))
        ForEach(Array(labelled.enumerated()), id: \.element.id) { index, hour in
          VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: OutlookVerdict.hour(hour.date))
              .foregroundStyle(.secondary)
            Text(verbatim: entry.degreesText(hour))
              .fontWeight(.semibold)
          }
          .font(.caption2)
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .frame(width: unit * CGFloat(step), alignment: .leading)
          .offset(x: unit * CGFloat(index * step))
        }
      }
      .frame(height: 27)
      .accessibilityHidden(true)

      ForEach(domains, id: \.self) { domain in
        if let pick = entry.pick(for: domain), !pick.stretches.isEmpty {
          WaxRibbon(stretches: pick.stretches, height: ribbonHeight)
        }
      }
    }
  }
}

/// A fact about the wax, set in a capsule so it reads as a value rather
/// than part of the sentence around it.
private struct Badge<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    HStack(spacing: 3) { content }
      .font(.caption2.weight(.semibold))
      .monospacedDigit()
      .lineLimit(1)
      .padding(.horizontal, 7)
      .padding(.vertical, 3)
      .background(.fill.tertiary, in: .capsule)
      .fixedSize()
  }
}

/// "−8° → −3°": the pick's published range for today's snow, from cold
/// to warm, or one temperature for a single-point wax.
private struct RangeBadge: View {
  let entry: WaxEntry
  let range: TempRangeC

  var body: some View {
    let ends = entry.rangeEnds(range)
    Badge {
      Text(verbatim: ends.from)
      if let to = ends.to {
        Image(systemName: "arrow.right")
          .font(.system(size: 7, weight: .heavy))
          .foregroundStyle(.secondary)
        Text(verbatim: to)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: entry.rangeText(range)))
  }
}

/// "+ KX20": the base layer to lay down first.
private struct PrepBadge: View {
  let advice: PreparationAdvice

  var body: some View {
    if let product = advice.product {
      Badge {
        Image(systemName: "plus")
          .font(.system(size: 7, weight: .heavy))
          .foregroundStyle(.secondary)
        Text(verbatim: product.code)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(advice.title)
    }
  }
}

/// The badges under a pick: its range, and the base when one is advised.
private struct PickBadges: View {
  let entry: WaxEntry
  let pick: DomainPick
  let top: WaxRecommendation
  /// Narrow layouts have room for one badge; the base matters more.
  var maxCount = 2
  /// True where the widget is big enough for a separate tap target on the base layer.
  var linksToDetail = false

  var body: some View {
    HStack(spacing: 4) {
      if let prep = pick.preparation, let base = prep.product {
        if maxCount > 1 { RangeBadge(entry: entry, range: top.matchedRange) }
        if linksToDetail {
          Link(destination: base.appURL) { PrepBadge(advice: prep) }
        } else {
          PrepBadge(advice: prep)
        }
      } else {
        RangeBadge(entry: entry, range: top.matchedRange)
      }
    }
  }
}

/// A fixed-width slot that a container stands in, bottom-aligned and
/// centred, so a slim tube and a wide tin leave text in the same place.
private struct IconColumn: View {
  let product: WaxProduct
  let width: CGFloat
  let height: CGFloat

  @Environment(\.widgetRenderingMode) private var renderingMode

  var body: some View {
    icon
      .frame(width: min(width, height * WaxIcon.aspect(for: product)), height: height)
      .frame(width: width, height: height, alignment: .bottom)
      .accessibilityHidden(true)
  }

  /// On a tinted or clear Home Screen only opacity survives, which would
  /// leave a solid silhouette; brightness is turned into opacity there.
  @ViewBuilder
  private var icon: some View {
    if renderingMode == .fullColor {
      WaxIcon(product: product)
    } else {
      WaxIcon(product: product).luminanceToAlpha()
    }
  }
}

/// What to show when a domain has nothing that fits.
private struct NoMatch: View {
  var body: some View {
    Text("Widget_NoMatch")
      .font(.caption)
      .foregroundStyle(.secondary)
      .multilineTextAlignment(.center)
  }
}

/// The runners-up as small containers with their codes. Where the widget
/// is big enough to tap one precisely, each opens that wax's details.
private struct AlternativesRow: View {
  let products: [WaxProduct]
  var iconHeight: CGFloat = 22
  var linksToDetail = false

  var body: some View {
    HStack(spacing: 10) {
      ForEach(products) { product in
        if linksToDetail {
          Link(destination: product.appURL) { item(product) }
        } else {
          item(product)
        }
      }
    }
  }

  private func item(_ product: WaxProduct) -> some View {
    HStack(spacing: 4) {
      IconColumn(product: product, width: iconHeight * 0.7, height: iconHeight)
      Text(verbatim: product.code)
        .font(.caption.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .fixedSize(horizontal: true, vertical: false)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: "\(product.code), \(product.name)"))
  }
}

/// "Lay down KX20 first", with the reason underneath.
private struct PrepLine: View {
  let advice: PreparationAdvice

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(advice.title)
        .font(.caption.weight(.semibold))
      Text(advice.detail)
        .font(.caption2)
        .foregroundStyle(.secondary)
        .lineLimit(2)
    }
    .accessibilityElement(children: .combine)
  }
}

/// Code over name: the two lines that identify the pick everywhere.
private struct WaxTitle: View {
  let product: WaxProduct
  var codeFont: Font = .title3
  var nameFont: Font = .caption

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(verbatim: product.code)
        .font(codeFont.weight(.bold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      Text(product.name)
        .font(nameFont)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
    .accessibilityElement(children: .combine)
  }
}

// MARK: - Small

private struct SmallWaxView: View {
  let entry: WaxEntry

  var body: some View {
    let domains = entry.domains(roomForTwo: entry.choice == .both)

    VStack(alignment: .leading, spacing: 0) {
      ConditionsLine(entry: entry, showsSnow: domains.count == 1)
      Spacer(minLength: 8)
      if domains.count == 1, let domain = domains.first {
        single(domain)
      } else {
        HStack(alignment: .bottom, spacing: 8) {
          ForEach(domains, id: \.self) { domain in
            column(domain)
          }
        }
      }
    }
  }

  /// The wax, then what the coming hours do to it, on the widget's floor.
  @ViewBuilder
  private func single(_ domain: WaxDomain) -> some View {
    if let pick = entry.pick(for: domain), let top = pick.top {
      VStack(alignment: .leading, spacing: 9) {
        HStack(alignment: .bottom, spacing: 10) {
          IconColumn(product: top.product, width: 44, height: 70)
          VStack(alignment: .leading, spacing: 4) {
            DomainLabel(domain: domain)
            WaxTitle(product: top.product, codeFont: .title2)
            if let prep = pick.preparation { PrepBadge(advice: prep) }
          }
        }
        if pick.verdict != nil {
          NextLine(verdict: pick.verdict)
        } else {
          RangeBadge(entry: entry, range: top.matchedRange)
        }
      }
    } else {
      VStack(alignment: .leading, spacing: 6) {
        DomainLabel(domain: domain)
        NoMatch()
      }
    }
  }

  private func column(_ domain: WaxDomain) -> some View {
    VStack(spacing: 4) {
      if let top = entry.pick(for: domain)?.top {
        IconColumn(product: top.product, width: 48, height: 60)
        Text(verbatim: top.product.code)
          .font(.headline.weight(.bold))
          .lineLimit(1)
          .minimumScaleFactor(0.7)
      } else {
        NoMatch().frame(height: 80)
      }
      DomainLabel(domain: domain)
    }
    .frame(maxWidth: .infinity)
  }
}

// MARK: - Medium

private struct MediumWaxView: View {
  let entry: WaxEntry

  var body: some View {
    let domains = entry.domains(roomForTwo: true)

    VStack(alignment: .leading, spacing: 0) {
      ConditionsLine(entry: entry, showsSnowName: true)
      Spacer(minLength: 8)
      if domains.count == 1, let domain = domains.first {
        hero(domain)
      } else {
        HStack(alignment: .bottom, spacing: 0) {
          ForEach(Array(domains.enumerated()), id: \.element) { index, domain in
            if index > 0 {
              Divider().padding(.horizontal, 12)
            }
            Link(destination: domain.appURL) { card(domain) }
          }
        }
      }
    }
  }

  /// One wax with its day: the pick on top, the hours along the bottom.
  @ViewBuilder
  private func hero(_ domain: WaxDomain) -> some View {
    if let pick = entry.pick(for: domain), let top = pick.top {
      VStack(alignment: .leading, spacing: 7) {
        HStack(alignment: .center, spacing: 12) {
          IconColumn(product: top.product, width: 36, height: entry.hours.isEmpty ? 88 : 54)
          VStack(alignment: .leading, spacing: 2) {
            DomainLabel(domain: domain)
            WaxTitle(product: top.product, codeFont: .title3)
          }
          Spacer(minLength: 6)
          VStack(alignment: .trailing, spacing: 5) {
            NextLine(verdict: pick.verdict)
            PickBadges(entry: entry, pick: pick, top: top, maxCount: 1)
          }
        }
        if !entry.hours.isEmpty {
          HoursTable(entry: entry, domains: [domain], ribbonHeight: 16)
        }
      }
    } else {
      VStack(alignment: .leading, spacing: 6) {
        DomainLabel(domain: domain)
        NoMatch()
      }
    }
  }

  /// One half of the grip-and-glide layout, on the same grid as the other
  /// half so their lines sit level.
  private func card(_ domain: WaxDomain) -> some View {
    HStack(alignment: .bottom, spacing: 10) {
      if let pick = entry.pick(for: domain), let top = pick.top {
        IconColumn(product: top.product, width: 44, height: 82)
        VStack(alignment: .leading, spacing: 4) {
          DomainLabel(domain: domain)
          WaxTitle(product: top.product)
          if let prep = pick.preparation { PrepBadge(advice: prep) }
          if pick.verdict != nil {
            NextLine(verdict: pick.verdict, font: .caption2)
          } else {
            RangeBadge(entry: entry, range: top.matchedRange)
          }
        }
      } else {
        VStack(alignment: .leading, spacing: 6) {
          DomainLabel(domain: domain)
          NoMatch()
        }
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .foregroundStyle(.primary)
  }
}

// MARK: - Large

private struct LargeWaxView: View {
  let entry: WaxEntry

  @Environment(\.widgetFamily) private var family

  /// The tall size has room for the artwork to be the size it is in the app.
  private func iconHeight(isOnly: Bool) -> CGFloat? {
    if family == .systemExtraLargePortrait { return isOnly ? 220 : 160 }
    return entry.hours.isEmpty ? nil : (isOnly ? 150 : 88)
  }

  var body: some View {
    let domains = entry.domains(roomForTwo: true)

    VStack(alignment: .leading, spacing: 10) {
      ConditionsLine(entry: entry, showsSnowName: true)

      ForEach(Array(domains.enumerated()), id: \.element) { index, domain in
        if index > 0 { Divider() }
        WaxSection(
          entry: entry, domain: domain, isOnly: domains.count == 1,
          iconHeight: iconHeight(isOnly: domains.count == 1))
      }

      if !entry.hours.isEmpty {
        HoursTable(entry: entry, domains: domains, ribbonHeight: 17)
      }
    }
    .foregroundStyle(.primary)
  }
}

/// One domain's pick with everything that goes with it, for the large and
/// extra-large widgets. The pick opens the app on its domain; the base
/// layer and each alternative open their own details.
private struct WaxSection: View {
  let entry: WaxEntry
  let domain: WaxDomain
  /// True when the section has the whole widget to itself.
  let isOnly: Bool
  var iconHeight: CGFloat?

  @Environment(\.widgetFamily) private var family

  var body: some View {
    let iconHeight = self.iconHeight ?? (isOnly ? 176 : 112)

    HStack(alignment: .center, spacing: 18) {
      if let pick = entry.pick(for: domain), let top = pick.top {
        Link(destination: domain.appURL) {
          IconColumn(product: top.product, width: iconHeight * 0.66, height: iconHeight)
        }

        VStack(alignment: .leading, spacing: 8) {
          Link(destination: domain.appURL) {
            VStack(alignment: .leading, spacing: 4) {
              DomainLabel(domain: domain)
              WaxTitle(
                product: top.product, codeFont: isOnly ? .largeTitle : .title,
                nameFont: isOnly ? .headline.weight(.regular) : .subheadline)
            }
          }

          PickBadges(entry: entry, pick: pick, top: top, linksToDetail: true)
          NextLine(verdict: pick.verdict)

          if isOnly, let prep = pick.preparation, let base = prep.product {
            Link(destination: base.appURL) { PrepLine(advice: prep) }
          }

          if !pick.alternatives.isEmpty, isOnly || entry.hours.isEmpty || family != .systemLarge {
            VStack(alignment: .leading, spacing: 5) {
              Eyebrow(title: "Also works")
              AlternativesRow(products: pick.alternatives, iconHeight: isOnly ? 28 : 22, linksToDetail: true)
            }
            .padding(.top, 2)
          }
        }
        Spacer(minLength: 0)
      } else {
        VStack(alignment: .leading, spacing: 6) {
          DomainLabel(domain: domain)
          NoMatch()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

// MARK: - Extra large (iPad)

/// The iPad's widest widget: grip and glide side by side, each with the
/// room the large widget gives a single wax.
private struct ExtraLargeWaxView: View {
  let entry: WaxEntry

  var body: some View {
    let domains = entry.domains(roomForTwo: true)

    VStack(alignment: .leading, spacing: 16) {
      ConditionsLine(entry: entry, showsSnowName: true)

      HStack(alignment: .center, spacing: 0) {
        ForEach(Array(domains.enumerated()), id: \.element) { index, domain in
          if index > 0 {
            Divider().padding(.horizontal, 18)
          }
          WaxSection(
            entry: entry, domain: domain, isOnly: domains.count == 1,
            iconHeight: domains.count == 1 ? 170 : 130)
        }
      }
      .frame(maxHeight: .infinity)

      if !entry.hours.isEmpty {
        HoursTable(entry: entry, domains: domains, step: 1)
      }
    }
    .foregroundStyle(.primary)
  }
}

// MARK: - Lock screen

private struct InlineWaxView: View {
  let entry: WaxEntry

  /// The coming change, when one wax is shown and there is one; it matters
  /// more than the temperature, which the weather complication has anyway.
  private var next: String? {
    guard entry.choice != .both, let domain = entry.domains(roomForTwo: false).first,
      let verdict = entry.pick(for: domain)?.verdict, case .changes = verdict
    else { return nil }
    return verdict.text
  }

  var body: some View {
    let codes = entry.domains(roomForTwo: entry.choice == .both)
      .compactMap { entry.pick(for: $0)?.top?.product.code }
    let codeText = codes.isEmpty ? nil : codes.joined(separator: " / ")
    let parts = [codeText, next ?? entry.temperatureDisplayText].compactMap { $0 }
    Label {
      if parts.isEmpty {
        Text("Widget_NoMatch")
      } else {
        Text(verbatim: parts.joined(separator: " · "))
      }
    } icon: {
      Image(systemName: entry.snowType?.iconName ?? "snowflake")
    }
  }
}

private struct CircularWaxView: View {
  let entry: WaxEntry

  var body: some View {
    let domain = entry.domains(roomForTwo: false).first ?? .grip
    if let top = entry.pick(for: domain)?.top, let temperature = entry.temperatureC {
      gauge(domain: domain, top: top, temperature: temperature)
    } else {
      plain(domain: domain)
    }
  }

  /// The ring is the pick's range for today's snow and the dot is today's
  /// temperature in it: at a glance, whether the wax is comfortably in its
  /// range or near an edge where the next grade over is worth carrying.
  private func gauge(domain: WaxDomain, top: WaxRecommendation, temperature: Int) -> some View {
    let range = top.matchedRange
    let lo = Double(min(range.min, temperature))
    let hi = Double(max(range.max, temperature))
    let bounds = lo == hi ? (lo - 1)...(hi + 1) : lo...hi

    return Gauge(value: Double(temperature), in: bounds) {
      DomainGlyph(domain: domain, size: 11)
    } currentValueLabel: {
      VStack(spacing: -1) {
        Text(verbatim: top.product.code)
          .font(.system(.body, design: .rounded).weight(.bold))
          .minimumScaleFactor(0.5)
          .lineLimit(1)
        Text(verbatim: entry.temperatureDegreesText ?? "")
          .font(.system(size: 9, weight: .medium))
          .monospacedDigit()
          .lineLimit(1)
      }
    }
    .gaugeStyle(.accessoryCircular)
    .widgetAccentable()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: "\(domain.title): \(top.product.code), \(top.product.name)"))
    .accessibilityValue(
      Text(verbatim: [entry.temperatureDisplayText, entry.rangeText(range)].compactMap { $0 }.joined(separator: ", ")))
  }

  private func plain(domain: WaxDomain) -> some View {
    ZStack {
      AccessoryWidgetBackground()
      VStack(spacing: 0) {
        DomainGlyph(domain: domain, size: 11)
        Text(verbatim: entry.pick(for: domain)?.top?.product.code ?? "–")
          .font(.system(.body, design: .rounded).weight(.bold))
          .minimumScaleFactor(0.5)
          .lineLimit(1)
        if let temperature = entry.temperatureDegreesText {
          Text(verbatim: temperature)
            .font(.system(size: 10, weight: .medium))
            .monospacedDigit()
        }
      }
      .padding(4)
    }
    .widgetAccentable()
  }
}

private struct RectangularWaxView: View {
  let entry: WaxEntry

  var body: some View {
    let domains = entry.domains(roomForTwo: entry.choice == .both)

    VStack(alignment: .leading, spacing: 1) {
      ForEach(domains, id: \.self) { domain in
        HStack(spacing: 6) {
          DomainGlyph(domain: domain, size: 13)
            .frame(width: 8)
          if let top = entry.pick(for: domain)?.top {
            Text(verbatim: top.product.code).fontWeight(.bold)
            Text(top.product.name).foregroundStyle(.secondary)
          } else {
            Text(verbatim: "–")
          }
        }
        .font(.headline)
        .lineLimit(1)
        .widgetAccentable()
      }

      if domains.count == 1, let domain = domains.first, let pick = entry.pick(for: domain), let top = pick.top {
        // Plain text: badges don't belong on the lock screen.
        Text(verbatim: nextLine(top: top, pick: pick))
          .font(.caption)
          .monospacedDigit()
          .lineLimit(1)
      }

      HStack(spacing: 4) {
        if let place = entry.placeName {
          Text(place)
            .lineLimit(1)
        }
        if entry.placeName != nil, entry.snowType != nil || entry.temperatureDisplayText != nil {
          Text(verbatim: "·")
        }
        if let snow = entry.snowType {
          Image(systemName: snow.iconName)
            .imageScale(.small)
            .accessibilityLabel(snow.title)
        }
        if let temperature = entry.temperatureDisplayText {
          Text(verbatim: temperature)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
        }
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// "+ KX20 · V45 from 14", or the range when no hours are known.
  private func nextLine(top: WaxRecommendation, pick: DomainPick) -> String {
    let base = pick.preparation?.product.map { "+ \($0.code)" }
    let ends = entry.rangeEnds(top.matchedRange)
    let range = ends.to.map { "\(ends.from) → \($0)" } ?? ends.from
    return [base, pick.verdict?.text ?? range].compactMap { $0 }.joined(separator: " · ")
  }
}

// MARK: - Coming hours widget

/// The day at a glance: the same table the large widget ends with, on its own.
struct WaxHoursView: View {
  let entry: WaxEntry

  @Environment(\.widgetFamily) private var family

  var body: some View {
    content
      .containerBackground(for: .widget) { WaxWidgetBackground(entry: entry) }
      .widgetURL(entry.domains(roomForTwo: false).first.map(\.appURL))
  }

  @ViewBuilder
  private var content: some View {
    if entry.state != .ready || entry.hours.isEmpty {
      WidgetMessage(state: entry.state == .ready ? .weatherUnavailable : entry.state, family: family)
    } else if family == .accessoryRectangular {
      columns
    } else {
      table
    }
  }

  private var table: some View {
    let domains = entry.domains(roomForTwo: true)
    return VStack(alignment: .leading, spacing: 0) {
      ConditionsLine(entry: entry, showsSnowName: true)
      Spacer(minLength: 6)
      HoursTable(entry: entry, domains: domains, ribbonHeight: domains.count == 1 ? 30 : 24)
      Spacer(minLength: 6)
      if let domain = domains.first {
        NextLine(verdict: entry.pick(for: domain)?.verdict)
      }
    }
  }

  /// Four moments, three hours apart: time, temperature, wax.
  private var columns: some View {
    let domain = entry.domains(roomForTwo: false).first ?? .grip
    let stretches = entry.pick(for: domain)?.stretches ?? []
    let shown = stride(from: 0, to: entry.hours.count, by: 3).prefix(4).map { entry.hours[$0] }
    // A grid, so a label that shrinks to fit doesn't lift its column.
    return Grid(horizontalSpacing: 4, verticalSpacing: 1) {
      GridRow {
        ForEach(shown) { hour in
          Text(verbatim: OutlookVerdict.hour(hour.date))
            .font(.caption2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
        }
      }
      GridRow {
        ForEach(shown) { hour in
          Text(verbatim: stretches.last { $0.from <= hour.date }?.product.code ?? "–")
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .widgetAccentable()
        }
      }
      GridRow {
        ForEach(shown) { hour in
          Text(verbatim: entry.degreesText(hour))
            .font(.caption2.weight(.medium))
        }
      }
    }
    .monospacedDigit()
    .lineLimit(1)
    .minimumScaleFactor(0.65)
  }
}

// MARK: - States

private struct WidgetMessage: View {
  let state: WaxEntry.State
  let family: WidgetFamily

  private var text: LocalizedStringKey {
    switch state {
    case .ready: return ""
    case .locked: return "Widget_Locked"
    case .needsPlace: return "Widget_NeedsPlace"
    case .needsLocation: return "Widget_NeedsLocation"
    case .weatherUnavailable: return "Widget_WeatherUnavailable"
    }
  }

  private var symbol: String {
    switch state {
    case .locked: return "lock.fill"
    case .needsPlace: return "mappin.and.ellipse"
    case .needsLocation: return "location.slash"
    default: return "cloud.snow"
    }
  }

  var body: some View {
    switch family {
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        Image(systemName: symbol)
          .font(.title3)
      }
      .accessibilityLabel(text)
    case .accessoryInline, .accessoryRectangular:
      Label(text, systemImage: symbol)
        .font(.caption)
    default:
      VStack(spacing: 8) {
        Image(systemName: symbol)
          .font(.title2)
          .foregroundStyle(.secondary)
        Text(text)
          .font(.caption)
          .multilineTextAlignment(.center)
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}
