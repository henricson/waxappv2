//
//  GetGripWidgetBundle.swift
//  GetGripWidget
//

import SwiftUI
import AppIntents
import WidgetKit

@main
struct GetGripWidgetBundle: WidgetBundle {
  var body: some Widget {
    WaxWidget()
    WaxHoursWidget()
    PrepGuideControl()
  }
}

struct WaxWidget: Widget {
  let kind = "WaxWidget"

  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: WaxWidgetIntent.self, provider: WaxWidgetProvider()) { entry in
      WaxWidgetView(entry: entry)
    }
    .configurationDisplayName("Wax of the Day")
    .description("Widget_Description")
    .supportedFamilies([
      // The extra-large sizes are iPad only: side by side when wide,
      // stacked when tall.
      .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .systemExtraLargePortrait,
      .accessoryInline, .accessoryCircular, .accessoryRectangular,
    ])
  }
}

/// Which wax hour by hour, for planning when to go.
struct WaxHoursWidget: Widget {
  let kind = "WaxHoursWidget"

  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: WaxWidgetIntent.self, provider: WaxWidgetProvider()) { entry in
      WaxHoursView(entry: entry)
    }
    .configurationDisplayName("Coming hours")
    .description("WidgetHours_Description")
    .supportedFamilies([.systemMedium, .accessoryRectangular])
  }
}

/// Straight to the step-by-step guide from Control Center, the Lock Screen
/// or the Action button.
struct PrepGuideControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "PrepGuideControl") {
      ControlWidgetButton(action: OpenPrepGuideIntent()) {
        Label("How to prep your skis", systemImage: "checklist")
      }
    }
    .displayName("How to prep your skis")
    .description("PrepControl_Description")
  }
}

#Preview("Hours", as: .systemMedium) {
  WaxHoursWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
  WaxEntry.sample(choice: .grip)
}

#Preview("Small", as: .systemSmall) {
  WaxWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
  WaxEntry.sample(choice: .both)
}

#Preview("Medium", as: .systemMedium) {
  WaxWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
  WaxEntry.sample(choice: .grip)
}

#Preview("Large", as: .systemLarge) {
  WaxWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
  WaxEntry.sample(choice: .glide)
}

#Preview("Extra large", as: .systemExtraLarge) {
  WaxWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
  WaxEntry.sample(choice: .grip)
}

#Preview("Circular", as: .accessoryCircular) {
  WaxWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
  WaxEntry.sample(choice: .glide)
}

#Preview("Rectangular", as: .accessoryRectangular) {
  WaxWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
  WaxEntry.sample(choice: .both)
}

#Preview("Inline", as: .accessoryInline) {
  WaxWidget()
} timeline: {
  WaxEntry.sample(choice: .automatic)
}
