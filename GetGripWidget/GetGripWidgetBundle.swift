//
//  GetGripWidgetBundle.swift
//  GetGripWidget
//

import SwiftUI
import WidgetKit

@main
struct GetGripWidgetBundle: WidgetBundle {
  var body: some Widget {
    WaxWidget()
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
