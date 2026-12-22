//
//  KlisterCanGraphic.swift
//  waxappv2
//
//  Klister tubes, drawn from the manufacturers' packshots. Both brands
//  photograph the tube standing on its cap, crimped seam up, so that is how
//  they are drawn here.
//
//  Swix KX:  aluminium tube printed in the grade colour, with the classic
//            diagonal "X" in the second colour
//            and a black knurled cap about half the tube's width.
//  Swix KN:  "Nero" — a black tube with a big crossed X of two colours.
//  Swix K:   universal klister in a silver tube with red and blue lines.
//  Rode:     glossy tube in the grade colour, white crimp band, white cap,
//            and a label band above the snowflake.
//
//  A 55–60 g tube is roughly three times as tall as it is wide.
//

import SwiftUI

// MARK: - Geometry

/// Body outline: full width at the crimp, tapering gently towards the
/// shoulder, then one continuous sweep in to the neck.
nonisolated struct KlisterTubeBody: Shape {
  var neckWidth: CGFloat = 0.54

  func path(in rect: CGRect) -> Path {
    let neckL = 0.5 - neckWidth / 2
    let neckR = 0.5 + neckWidth / 2

    var path = Path()
    path.move(to: rect.unit(0.015, 0.045))
    path.addLine(to: rect.unit(0.985, 0.045))
    path.addLine(to: rect.unit(0.925, 0.780))
    path.addCurve(
      to: rect.unit(neckR, 0.862),
      control1: rect.unit(0.915, 0.830),
      control2: rect.unit(neckR + 0.10, 0.850))
    path.addLine(to: rect.unit(neckL, 0.862))
    path.addCurve(
      to: rect.unit(0.075, 0.780),
      control1: rect.unit(neckL - 0.10, 0.850),
      control2: rect.unit(0.085, 0.830))
    path.closeSubpath()
    return path
  }
}

/// The flattened, folded seam at the top of the tube.
nonisolated struct KlisterTubeCrimp: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addRoundedRect(
      in: CGRect(origin: rect.unit(0.0, 0.0), size: CGSize(width: rect.width, height: 0.062 * rect.height)),
      cornerSize: CGSize(width: 0.05 * rect.width, height: 0.05 * rect.width)
    )
    return path
  }
}

/// A single crease pressed across the seam.
nonisolated struct KlisterCrimpCrease: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.move(to: rect.unit(0.04, 0.040))
    path.addLine(to: rect.unit(0.96, 0.040))
    return path
  }
}

nonisolated struct KlisterTubeCap: Shape {
  var width: CGFloat = 0.56

  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addRoundedRect(
      in: CGRect(
        origin: rect.unit(0.5 - width / 2, 0.850),
        size: CGSize(width: width * rect.width, height: 0.148 * rect.height)),
      cornerSize: CGSize(width: 0.06 * rect.width, height: 0.06 * rect.width),
      style: .continuous
    )
    return path
  }
}

/// Knurling on the cap, only drawn once the cap is big enough to show it.
nonisolated struct KlisterCapKnurl: Shape {
  var width: CGFloat = 0.56

  func path(in rect: CGRect) -> Path {
    var path = Path()
    let count = 9
    let left = 0.5 - width / 2 + 0.05
    let right = 0.5 + width / 2 - 0.05
    for index in 0..<count {
      let x = left + (right - left) * CGFloat(index) / CGFloat(count - 1)
      path.move(to: rect.unit(x, 0.868))
      path.addLine(to: rect.unit(x, 0.982))
    }
    return path
  }
}

// MARK: - Shared tube

private struct KlisterTube<Print: View>: View {
  var tubeColor: Color
  var crimpColor: Color
  var capColor: Color
  var aspect: CGFloat = 0.33
  var glossy = false
  @ViewBuilder var print: (CGSize) -> Print

  var body: some View {
    ContainerCanvas(aspect: aspect, baseline: 0.965) { size in
      let line = size.height * 0.0035

      ZStack(alignment: .topLeading) {
        KlisterTubeBody().fill(tubeColor)
        print(size)
          .frame(width: size.width, height: size.height, alignment: .topLeading)
          .mask(KlisterTubeBody())
        KlisterTubeBody().cylinderLit()
        if glossy {
          // Gloss lacquer catches a second, sharper streak.
          KlisterTubeBody().fill(ContainerLight.plasticSheen).blendMode(.screen).opacity(0.7)
        }
        KlisterTubeBody().stroke(.black.opacity(0.20), lineWidth: line)

        KlisterTubeCrimp().fill(crimpColor)
        KlisterTubeCrimp().flatLit()
        KlisterCrimpCrease().stroke(.black.opacity(0.18), lineWidth: line)
        KlisterTubeCrimp().stroke(.black.opacity(0.20), lineWidth: line)

        KlisterTubeCap().fill(capColor)
        KlisterTubeCap().cylinderLit()
        if PrintDetail.showsFineDetail(height: size.height) {
          KlisterCapKnurl()
            .stroke(capColor.isLight ? .black.opacity(0.10) : .white.opacity(0.10), lineWidth: line)
        }
        KlisterTubeCap().stroke(.black.opacity(0.30), lineWidth: line)
      }
      .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
  }
}

/// A label wrapped round the tube, from the crimp down. `radius` is in
/// fractions of the width; the shoulder comes at about 4.4 radii.
private func tubeLabel(_ print: @escaping (LabelPrinter) -> Void) -> WrappedLabel {
  WrappedLabel(top: 0.062, radius: 0.490, rim: 0.013, print: print)
}

extension LabelPrinter {
  /// Code set up the tube the way Swix prints it, reading bottom to top.
  fileprivate func tubeCode(_ code: String, y: CGFloat, x: CGFloat = 0, color: Color) {
    text(
      code, .condensed, cap: 0.62, at: CGPoint(x: x, y: y), color: color,
      angle: .degrees(-90), slant: 0.12, maxWidth: 1.9)
  }

  /// The single range printed by the cap.
  fileprivate func tubeTemperature(_ product: WaxProduct, y: CGFloat, color: Color) {
    let printed = WaxPrint.temperatures(product)
    guard let range = printed.old ?? printed.new else { return }
    text(range, .small, cap: 0.19, at: CGPoint(x: 0, y: y), color: color, maxWidth: 1.2)
  }
}

// MARK: - Swix KX

struct KlisterCanView: View {
  let product: WaxProduct

  var body: some View {
    let look = WaxPrint.kxTube(product.code)
    KlisterTube(tubeColor: look.tube, crimpColor: look.tube, capColor: Color(white: 0.10)) { size in
      tubeLabel { p in
        // The big X: a broad stroke rising to the right, crossed by a
        // narrower one. The broad one carries the colour name.
        let middle = CGPoint(x: 0, y: 2.86)
        let slope = Angle.degrees(-40)
        p.fill(p.band(through: middle, angle: .degrees(40), thickness: 0.24, length: 6), look.cross)
        p.fill(p.band(through: middle, angle: slope, thickness: 0.44, length: 6), look.cross)

        if PrintDetail.showsText(height: size.height) {
          p.tubeCode(product.code, y: 1.10, color: look.ink)
        }
        if PrintDetail.showsNames(height: size.height), let name = WaxPrint.name(product) {
          p.text(
            name, .small, cap: 0.20, at: middle, color: look.cross.contrastingTextColor == .black ? .black.opacity(0.75) : .white,
            angle: slope, maxWidth: 1.75)
        }
        if PrintDetail.showsSmallPrint(height: size.height) {
          p.tubeTemperature(product, y: 4.16, color: look.ink)
        }
      }
    }
  }
}

// MARK: - Swix KN Nero

struct KlisterNeroView: View {
  let product: WaxProduct

  var body: some View {
    let look = WaxPrint.neroTube(product.code)
    KlisterTube(tubeColor: Color(white: 0.09), crimpColor: Color(white: 0.12), capColor: Color(white: 0.09)) { size in
      tubeLabel { p in
        // Each stroke of the X is three parallel lines.
        let isSmall = !PrintDetail.showsNames(height: size.height)
        for (color, angle) in [(look.rising, -44.0), (look.falling, 44.0)] {
          let turn = Angle.degrees(angle)
          for lane in isSmall ? [0] : [-1, 0, 1] as [CGFloat] {
            let point = CGPoint(x: -sin(turn.radians) * lane * 0.15, y: 2.96 + cos(turn.radians) * lane * 0.15)
            p.fill(p.band(through: point, angle: turn, thickness: isSmall ? 0.26 : 0.085, length: 6), color)
          }
        }
        if PrintDetail.showsText(height: size.height) {
          p.tubeCode(product.code, y: 1.06, color: WaxPrint.NeroTube.ink)
        }
        if PrintDetail.showsSmallPrint(height: size.height) {
          p.tubeTemperature(product, y: 4.16, color: .white.opacity(0.85))
        }
      }
    }
  }
}

// MARK: - Swix K universal

struct KlisterUniversalView: View {
  let product: WaxProduct

  var body: some View {
    let silver = WaxPrint.universalFoil(product.code)
    KlisterTube(tubeColor: silver, crimpColor: silver, capColor: Color(white: 0.10)) { size in
      tubeLabel { p in
        // Red, blue, red lines that zigzag once on their way down.
        let isSmall = !PrintDetail.showsNames(height: size.height)
        let lines: [(CGFloat, Color)] = [(-0.13, WaxPrint.universalRed), (0, WaxPrint.universalBlue), (0.13, WaxPrint.universalRed)]
        for (offset, color) in lines {
          var line = Path()
          line.addLines([
            CGPoint(x: -0.70 + offset, y: -0.1), CGPoint(x: -0.70 + offset, y: 0.70),
            CGPoint(x: -0.48 + offset, y: 0.95), CGPoint(x: -0.70 + offset, y: 1.20),
            CGPoint(x: -0.48 + offset, y: 1.45), CGPoint(x: -0.70 + offset, y: 1.70),
            CGPoint(x: -0.70 + offset, y: 5.2),
          ])
          p.stroke(line, color, width: isSmall ? 0.12 : 0.075)
        }
        if PrintDetail.showsText(height: size.height) {
          p.tubeCode(product.code, y: isSmall ? 2.5 : 3.05, x: 0.24, color: WaxPrint.universalRed)
        }
        if PrintDetail.showsNames(height: size.height), let name = WaxPrint.name(product) {
          p.text(
            name, .small, cap: 0.24, at: CGPoint(x: 0.24, y: 1.15), color: WaxPrint.universalBlue,
            angle: .degrees(-90), maxWidth: 1.6)
        }
      }
    }
  }
}

// MARK: - Rode klister

struct RodeKlisterView: View {
  let product: WaxProduct

  var body: some View {
    let look = WaxPrint.rodeTube(product.code)
    KlisterTube(
      tubeColor: look.body, crimpColor: look.crimp, capColor: Color(white: 0.96),
      aspect: 0.29, glossy: true
    ) { size in
      tubeLabel { p in
        // The crimp's band runs a little way down the tube.
        p.fill(p.rect(x: -1.7...1.7, y: -0.2...0.22), look.crimp)

        // Label band: the code, and the colour name under it.
        let hasName = PrintDetail.showsNames(height: size.height)
        p.fill(p.rect(x: -1.7...1.7, y: (hasName ? 1.30 : 1.75)...2.62), look.label)
        if PrintDetail.showsText(height: size.height) {
          p.text(
            product.code, .condensed, cap: hasName ? 0.50 : 0.46, at: CGPoint(x: 0, y: hasName ? 1.76 : 2.18),
            color: look.ink, maxWidth: 1.5)
        }
        if hasName, let name = WaxPrint.name(product) {
          p.text(name, .small, cap: 0.17, at: CGPoint(x: 0, y: 2.32), color: look.ink, maxWidth: 1.5)
        }

        p.pictogram(LabelPictogram.snowflake(weight: 0.17), at: CGPoint(x: 0, y: 3.62), size: 0.66, color: look.flake)
        if PrintDetail.showsSmallPrint(height: size.height) {
          p.tubeTemperature(product, y: 0.74, color: look.body.isLight ? .black.opacity(0.75) : .white)
        }
      }
    }
  }
}

// MARK: - Preview

#Preview("Klister") {
  let ids = ["swix.KX75", "swix.KX45N", "swix.KN44", "swix.K21S", "rode.K40", "rode.K90"]
  HStack(alignment: .bottom, spacing: 18) {
    ForEach(ids.compactMap(WaxCatalog.product(withID:))) { WaxIcon(product: $0) }
  }
  .frame(height: 240)
  .padding()
}
