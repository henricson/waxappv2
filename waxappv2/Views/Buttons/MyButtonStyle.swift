//
//  MyButtonStyle.swift
//  waxappv2
//
//  Created by Herman Henriksen on 26/01/2026.
//

import SwiftUI

struct CircleBackgroundButtonStyle: ButtonStyle {
  let backgroundColor: Color

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .background(
        Circle()
          .fill(backgroundColor)
      )
  }
}

extension ButtonStyle where Self == CircleBackgroundButtonStyle {
  static func circleBackground(_ color: Color) -> CircleBackgroundButtonStyle {
    CircleBackgroundButtonStyle(backgroundColor: color)
  }
}

/// Subtle spring-scale and dim press feedback for custom cards and chips,
/// replacing dead `.plain` buttons so every interactive surface responds to touch.
struct TactileCardButtonStyle: ButtonStyle {
  var pressedScale: CGFloat = 0.97

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed ? pressedScale : 1)
      .opacity(configuration.isPressed ? 0.82 : 1)
      .animation(.snappy(duration: 0.16), value: configuration.isPressed)
  }
}

extension ButtonStyle where Self == TactileCardButtonStyle {
  static var tactileCard: TactileCardButtonStyle { TactileCardButtonStyle() }

  static func tactileCard(scale: CGFloat) -> TactileCardButtonStyle {
    TactileCardButtonStyle(pressedScale: scale)
  }
}
