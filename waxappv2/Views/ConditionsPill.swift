//
//  ConditionsPill.swift
//  waxappv2
//
//  What ties the main screen together. The pill above the pick says which
//  conditions it is for, and leads to the controls that set them. Once the
//  pick has scrolled away, the bar keeps a small one in view, so moving the
//  temperature or the snow visibly changes the wax.
//

import SwiftUI

/// The conditions on screen in words: "−6° · Fine-grained · Now".
struct ConditionsText {
  let recStore: RecommendationStore
  let hasWeather: Bool
  let unitRaw: String

  var temperature: String {
    TemperatureDisplay(unit: TemperatureUnit(rawValue: unitRaw) ?? TemperaturePreference.currentUnit())
      .degreesOnlyString(fromCelsius: recStore.effectiveTemperature)
      .replacingOccurrences(of: "-", with: "\u{2212}")
  }

  var snow: String { recStore.effectiveSnowType.shortTitle }

  /// True when set by hand, so neither the forecast now nor for an hour.
  var isAdjusted: Bool {
    hasWeather && !recStore.isSameAsWeatherKit && recStore.activePreview == nil
  }

  /// True when there is a "now" to go back to.
  var canReturn: Bool { isAdjusted || (hasWeather && recStore.activePreview != nil) }

  var time: String? {
    guard hasWeather else { return nil }
    if let hour = recStore.activePreview { return OutlookVerdict.hour(hour.date) }
    return isAdjusted ? String(localized: "Adjust_Adjusted") : String(localized: "Outlook_Now")
  }

  var line: String { [temperature, snow, time].compactMap { $0 }.joined(separator: " · ") }
}

struct ConditionsPill: View {
  let text: ConditionsText
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 7) {
        Image(systemName: text.isAdjusted ? "slider.horizontal.3" : text.recStore.effectiveSnowType.iconName)
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.secondary)
        Text(verbatim: text.line)
          .font(.subheadline.weight(.semibold))
          .monospacedDigit()
          .contentTransition(.numericText())
        Image(systemName: "chevron.down")
          .font(.caption2.weight(.bold))
          .foregroundStyle(.secondary)
      }
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .padding(.horizontal, 14)
      .padding(.vertical, 8)
      .background(.fill.tertiary, in: .capsule)
      .contentShape(.capsule)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(verbatim: text.line))
    .accessibilityHint(Text("Adjust_Title"))
    .accessibilityIdentifier("conditionsPill")
  }
}

/// The pick in one line, pinned while the big one is out of sight.
struct PickBar: View {
  let product: WaxProduct
  let text: ConditionsText
  let onShowPick: () -> Void
  let onReturn: () -> Void

  var body: some View {
    HStack(spacing: 10) {
      Button(action: onShowPick) {
        HStack(spacing: 11) {
          WaxIcon(product: product)
            .frame(width: 26, height: 38)
            .id(product.id)
            .transition(.blurReplace)
          VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: "\(product.code) \(product.name)")
              .font(.subheadline.weight(.semibold))
            Text(verbatim: text.line)
              .font(.caption)
              .monospacedDigit()
              .foregroundStyle(.secondary)
              .contentTransition(.numericText())
          }
          .lineLimit(1)
          Spacer(minLength: 0)
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("pickBar")

      if text.canReturn {
        ReturnToNowButton(action: onReturn)
          .transition(.blurReplace)
      }
    }
    .padding(.leading, 14)
    .padding(.trailing, 10)
    .padding(.vertical, 8)
    .frame(maxWidth: 480)
    .glassEffect(.regular, in: .rect(cornerRadius: 24))
    .animation(.smooth(duration: 0.3), value: product.id)
    .animation(.smooth(duration: 0.3), value: text.canReturn)
  }
}

struct ReturnToNowButton: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Label("Adjust_Return", systemImage: "arrow.uturn.backward")
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.tint.opacity(0.14), in: .capsule)
        .contentShape(.capsule)
    }
    .buttonStyle(.plain)
    .foregroundStyle(.tint)
    .accessibilityIdentifier("returnToNow")
  }
}
