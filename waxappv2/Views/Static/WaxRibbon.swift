//
//  WaxRibbon.swift
//  waxappv2
//
//  The coming hours as a strip of wax: each stretch in its wax's own colour
//  and as long as it lasts, so a change of wax is a change of colour. Used on
//  the main screen and in the widgets.
//

import SwiftUI

struct WaxRibbon: View {
  let stretches: [WaxStretch]
  var height: CGFloat = 20
  var gap: CGFloat = 2

  var body: some View {
    GeometryReader { proxy in
      let hours = max(1, stretches.reduce(0) { $0 + $1.hours })
      let unit = proxy.size.width / CGFloat(hours)

      HStack(spacing: 0) {
        ForEach(stretches) { stretch in
          let width = max(0, unit * CGFloat(stretch.hours) - gap)
          RibbonSegment(product: stretch.product, width: width, height: height)
            .padding(.trailing, gap)
        }
      }
    }
    .frame(height: height)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: spoken))
  }

  /// "V40, V45 from 14, V40 from 20".
  private var spoken: String {
    stretches.enumerated().map { index, stretch in
      index == 0
        ? stretch.product.code
        : OutlookVerdict.changes(to: stretch.product, at: stretch.from).text
    }.joined(separator: ", ")
  }
}

private struct RibbonSegment: View {
  let product: WaxProduct
  let width: CGFloat
  let height: CGFloat

  var body: some View {
    let color = Color(hex: product.backgroundColor) ?? .accentColor
    // As large as the segment allows; when even small type has no room, the
    // colour speaks alone.
    let size = min(height * 0.58, (width - 4) / (0.64 * CGFloat(product.code.count)))
    let hasRoom = size >= 8.5

    RoundedRectangle(cornerRadius: height * 0.32, style: .continuous)
      .fill(color)
      .overlay {
        if hasRoom {
          Text(verbatim: product.code)
            .font(.system(size: size, weight: .bold, design: .rounded))
            .foregroundStyle(color.contrastingTextColor)
            .lineLimit(1)
            .fixedSize()
        }
      }
      .frame(width: width, height: height)
  }
}
