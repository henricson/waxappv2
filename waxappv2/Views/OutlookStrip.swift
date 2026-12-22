//
//  OutlookStrip.swift
//  waxappv2
//
//  The coming hours on the main screen: the temperature each hour, and under
//  it a ribbon of the wax that suits it. Tapping an hour shows the whole
//  screen as it will be then; tapping "Now" comes back.
//

import SwiftUI

struct OutlookStrip: View {
  @Environment(RecommendationStore.self) private var recStore
  @AppStorage(TemperaturePreference.defaultsKey) private var temperatureUnitRaw: String = ""

  @ScaledMetric(relativeTo: .subheadline) private var cellWidth: CGFloat = 52

  var body: some View {
    let hours = recStore.outlook.hours

    ScrollView(.horizontal) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 0) {
          ForEach(Array(hours.enumerated()), id: \.element.id) { index, hour in
            cell(hour, isNow: index == 0)
              .frame(width: cellWidth)
          }
        }
        WaxRibbon(stretches: recStore.stretches, height: 24, gap: 3)
          .frame(width: cellWidth * CGFloat(hours.count))
      }
      .padding(.horizontal)
    }
    .scrollIndicators(.hidden)
    .sensoryFeedback(.selection, trigger: recStore.previewedHour)
  }

  private func isSelected(_ hour: OutlookHour, isNow: Bool) -> Bool {
    if let preview = recStore.activePreview { return preview.id == hour.id }
    return isNow && recStore.isSameAsWeatherKit
  }

  private func cell(_ hour: OutlookHour, isNow: Bool) -> some View {
    let selected = isSelected(hour, isNow: isNow)
    let display = TemperatureDisplay(
      unit: TemperatureUnit(rawValue: temperatureUnitRaw) ?? TemperaturePreference.currentUnit())
    let time = isNow ? String(localized: "Outlook_Now") : OutlookVerdict.hour(hour.date)
    let temperature = display.degreesOnlyString(fromCelsius: hour.conditions.temperatureC)
      .replacingOccurrences(of: "-", with: "\u{2212}")

    return Button {
      withAnimation(.smooth(duration: 0.35)) {
        if isNow { recStore.returnToNow() } else { recStore.preview(hour) }
      }
    } label: {
      VStack(spacing: 5) {
        Text(verbatim: time)
          .font(.caption2.weight(.medium))
          .foregroundStyle(selected ? .primary : .secondary)
        Image(systemName: hour.conditions.snowType.iconName)
          .font(.caption2)
          .foregroundStyle(.secondary)
          .frame(height: 14)
        Text(verbatim: temperature)
          .font(.subheadline.weight(.semibold))
          .monospacedDigit()
      }
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 8)
      .background {
        if selected {
          RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.fill.secondary)
        }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(verbatim: "\(time), \(temperature), \(hour.conditions.snowType.title)"))
    .accessibilityAddTraits(selected ? [.isSelected] : [])
  }
}
