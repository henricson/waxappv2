//
//  GliderGraphics.swift
//  waxappv2
//
//  Glide-wax packaging, drawn from the Pro by Swix packshots.
//
//    PS / HS   — 60 g bar in a clear clamshell with a frosted hang tab. The
//                printed card is white above and grade colour below, split
//                by a jagged mountain ridge with a slate range behind it and
//                a grey temperature disc on the ridge. About 1.8 : 1.
//    TS        — the same clamshell in its squarer 40 g size, with a
//                charcoal card instead of white. About 1.5 : 1.
//    BP        — base prep still ships in the older 180 g pack: a red head,
//                a black stripe slanting up to the right, and the grade
//                colour below. About 2.5 : 1.
//    HS Liquid — a slim 125 ml aerosol printed in the grade colour, with a
//                cream dome overcap. About 3.6 : 1.
//    TSP       — a tall powder canister with a flat white cap, the card
//                fading from white into the grade colour. About 2.85 : 1.
//

import SwiftUI

// MARK: - Pro clamshell

/// Clear plastic clamshell, including the hang tab at the top.
nonisolated struct ProCaseOutline: Shape {
  var tabDepth: CGFloat

  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addRoundedRect(
      in: CGRect(origin: rect.unit(0, tabDepth * 0.8), size: CGSize(width: rect.width, height: (1 - tabDepth * 0.8) * rect.height)),
      cornerSize: CGSize(width: 0.075 * rect.width, height: 0.075 * rect.width),
      style: .continuous
    )
    // Hang tab: a shallow rounded trapezoid.
    var tab = Path()
    tab.move(to: rect.unit(0.20, tabDepth))
    tab.addLine(to: rect.unit(0.27, 0.004))
    tab.addLine(to: rect.unit(0.73, 0.004))
    tab.addLine(to: rect.unit(0.80, tabDepth))
    tab.closeSubpath()
    path.addPath(tab.strokedPath(StrokeStyle(lineWidth: 0.02 * rect.width, lineJoin: .round)))
    path.addPath(tab)
    return path
  }
}

/// The oval euro slot punched through the tab.
nonisolated struct ProCaseSlot: Shape {
  var tabDepth: CGFloat

  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addRoundedRect(
      in: CGRect(origin: rect.unit(0.37, tabDepth * 0.30), size: CGSize(width: 0.26 * rect.width, height: tabDepth * 0.38 * rect.height)),
      cornerSize: CGSize(width: tabDepth * 0.19 * rect.height, height: tabDepth * 0.19 * rect.height)
    )
    return path
  }
}

/// The printed card inside the case.
nonisolated struct ProCaseCard: Shape {
  var tabDepth: CGFloat

  func path(in rect: CGRect) -> Path {
    let inset = 0.075
    var path = Path()
    path.addRoundedRect(
      in: CGRect(
        origin: rect.unit(inset, tabDepth + 0.025),
        size: CGSize(width: (1 - 2 * inset) * rect.width, height: (1 - tabDepth - 0.050) * rect.height)),
      cornerSize: CGSize(width: 0.035 * rect.width, height: 0.035 * rect.width),
      style: .continuous
    )
    return path
  }
}

/// Shared clamshell: case, tab, card and wax edge. `print` is laid out in
/// the full drawing's coordinates.
private struct ProClamshell<Print: View>: View {
  var aspect: CGFloat
  var tabDepth: CGFloat
  var cardColor: Color
  var waxColor: Color
  @ViewBuilder var print: (CGSize) -> Print

  var body: some View {
    ContainerCanvas(aspect: aspect, baseline: 0.965) { size in
      let line = size.height * 0.004

      ZStack(alignment: .topLeading) {
        // Clear case, read as a cool frosted rim against any background.
        ProCaseOutline(tabDepth: tabDepth)
          .fill(LinearGradient(
            colors: [Color(white: 0.94), Color(white: 0.84)],
            startPoint: .topLeading, endPoint: .bottomTrailing))

        // The wax bar shows through the clear case, faintly tinting it.
        ProCaseOutline(tabDepth: tabDepth)
          .fill(waxColor.opacity(0.10))

        ProCaseCard(tabDepth: tabDepth).fill(cardColor)
        print(size)
          .frame(width: size.width, height: size.height, alignment: .topLeading)
          .mask(ProCaseCard(tabDepth: tabDepth))
        ProCaseCard(tabDepth: tabDepth).flatLit()
        ProCaseCard(tabDepth: tabDepth).stroke(.black.opacity(0.14), lineWidth: line)

        // Moulded plastic takes a hard streak, not a soft curve.
        ProCaseOutline(tabDepth: tabDepth)
          .fill(ContainerLight.plasticSheen)
          .blendMode(.screen)
          .opacity(0.8)
        ProCaseOutline(tabDepth: tabDepth).stroke(.black.opacity(0.16), lineWidth: line)
        ProCaseOutline(tabDepth: tabDepth).stroke(.white.opacity(0.55), lineWidth: line * 0.6)

        ProCaseSlot(tabDepth: tabDepth).fill(Color(white: 0.62))
        ProCaseSlot(tabDepth: tabDepth).stroke(.black.opacity(0.20), lineWidth: line * 0.8)
      }
      .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
  }
}

/// The white or charcoal Pro card: ridge, slate range, disc and code.
private struct ProCardPrint: View {
  var size: CGSize
  var gradeColor: Color
  var ridgeTop: CGFloat
  var code: String
  var letterColor: Color
  /// Polar's card stays white: only the ridge line is printed in colour.
  var isOutline = false
  var band: TempRangeC?
  var weight: String

  var body: some View {
    ZStack(alignment: .topLeading) {
      if isOutline {
        SwixRidge(top: ridgeTop, depth: 0.15)
          .stroke(gradeColor, lineWidth: size.height * 0.022)
      } else {
        SwixRidge(top: ridgeTop - 0.020, depth: 0.15, isBackdrop: true)
          .fill(Color(red: 0.42, green: 0.45, blue: 0.50))
        SwixRidge(top: ridgeTop, depth: 0.15)
          .fill(gradeColor)
        SwixRidge(top: ridgeTop, depth: 0.15)
          .stroke(.white.opacity(0.85), lineWidth: size.height * 0.004)
      }

      if PrintDetail.showsFineDetail(height: size.height) {
        TemperatureDisc(diameter: size.width * 0.27)
          .overlay {
            if PrintDetail.showsSmallPrint(height: size.height), let band {
              Text(verbatim: "\(band.max)°/\(band.min)°")
                .font(.system(size: size.width * 0.062, weight: .bold).width(.condensed))
                .foregroundStyle(.white)
                .fixedSize()
            }
          }
          .position(x: size.width * 0.28, y: size.height * (ridgeTop + 0.10))
      }

      if PrintDetail.showsText(height: size.height) {
        let parts = PrintedCode.split(code)
        PrintedCode(
          letters: parts.letters, digits: parts.digits,
          size: size.width * 0.40, letterColor: letterColor, digitColor: gradeColor
        )
        .position(x: size.width * 0.50, y: size.height * (ridgeTop - 0.14))
      }

      if PrintDetail.showsNames(height: size.height) {
        Text(verbatim: "PRO")
          .font(.system(size: size.width * 0.075, weight: .heavy).width(.expanded))
          .foregroundStyle(letterColor)
          .position(x: size.width * 0.50, y: size.height * (ridgeTop - 0.31))
      }
      if PrintDetail.showsSmallPrint(height: size.height) {
        Text(verbatim: weight)
          .font(.system(size: size.width * 0.060, weight: .bold).width(.condensed))
          .foregroundStyle(isOutline ? gradeColor : gradeColor.contrastingTextColor.opacity(0.85))
          .position(x: size.width * 0.82, y: size.height * 0.93)
      }
    }
  }
}

/// PS and HS: white card, 60 g.
struct GlideBlockGraphic: View {
  let product: WaxProduct

  private var code: String { product.code }

  var body: some View {
    let bodyColor = WaxPrint.glideGrade(code)
    let isPolar = code == "PSP"
    ProClamshell(aspect: 0.55, tabDepth: 0.080, cardColor: Color(white: 0.975), waxColor: bodyColor) { size in
      ProCardPrint(
        size: size, gradeColor: bodyColor, ridgeTop: 0.585, code: code,
        letterColor: isPolar ? bodyColor : Color(red: 0.50, green: 0.53, blue: 0.57), isOutline: isPolar,
        band: product.band, weight: "60 g")
    }
  }
}

/// TS Black: charcoal card, squarer 40 g.
struct GlideBlackGraphic: View {
  let product: WaxProduct

  private var code: String { product.code }

  var body: some View {
    ProClamshell(aspect: 0.67, tabDepth: 0.100, cardColor: .ink("#6C7074"), waxColor: Color(white: 0.12)) { size in
      ProCardPrint(size: size, gradeColor: WaxPrint.glideGrade(code), ridgeTop: 0.600, code: code, letterColor: .white, band: product.band, weight: "40 g")
    }
  }
}

// MARK: - Base prep

/// Older full-colour 180 g pack: red head, black slanted stripe, grade body.
struct GlideBasePrepGraphic: View {
  let product: WaxProduct

  private var code: String { product.code }

  static let headRed = Color.ink("#E1242F")

  var body: some View {
    let look = WaxPrint.basePrep(code)
    ProClamshell(aspect: 0.40, tabDepth: 0.030, cardColor: look.body, waxColor: look.body) { size in
      ZStack(alignment: .topLeading) {
        DiagonalBand(left: -0.045, right: -0.105, thickness: 0.30).fill(Self.headRed)
        DiagonalBand(left: 0.245, right: 0.185, thickness: 0.035).fill(Color(white: 0.08))

        if PrintDetail.showsText(height: size.height) {
          let angle = DiagonalBand.angle(left: 0.245, right: 0.185, in: size)
          VStack(spacing: size.height * 0.006) {
            PrintedCode(letters: code, size: size.width * 0.36, letterColor: look.code, italic: true)
            if PrintDetail.showsNames(height: size.height), let name = WaxPrint.name(product) {
              Text(verbatim: "BASEPREP")
                .foregroundStyle(look.second)
              Text(verbatim: name)
                .foregroundStyle(look.code)
            }
          }
          .font(.system(size: size.width * 0.125, weight: .heavy).width(.condensed))
          .italic()
          .fixedSize()
          .rotationEffect(angle)
          .position(x: size.width * 0.50, y: size.height * (PrintDetail.showsNames(height: size.height) ? 0.42 : 0.38))
        }
      }
    }
  }
}

// MARK: - HS Liquid aerosol

/// Can and dome overcap share a diameter, and the same rim ellipse at the
/// foot and at the seam.
nonisolated enum AerosolGeometry {
  static let rim: CGFloat = 0.012
  static let can = CylinderSide(left: 0, right: 1, top: 0.215, bottom: 0.980, rim: rim)
}

nonisolated struct AerosolCap: Shape {
  func path(in rect: CGRect) -> Path {
    let bulge = 0.225 + AerosolGeometry.rim * 4 / 3
    var path = Path()
    path.move(to: rect.unit(0.0, 0.225))
    path.addLine(to: rect.unit(0.0, 0.070))
    path.addCurve(
      to: rect.unit(1.0, 0.070),
      control1: rect.unit(0.0, -0.020),
      control2: rect.unit(1.0, -0.020))
    path.addLine(to: rect.unit(1.0, 0.225))
    path.addCurve(to: rect.unit(0.0, 0.225), control1: rect.unit(1.0, bulge), control2: rect.unit(0.0, bulge))
    path.closeSubpath()
    return path
  }
}

struct GlideLiquidGraphic: View {
  let product: WaxProduct

  private static let cream = Color(red: 0.965, green: 0.960, blue: 0.930)

  var body: some View {
    ContainerCanvas(aspect: 0.28, baseline: 0.975) { size in
      let line = size.height * 0.003

      ZStack(alignment: .topLeading) {
        AerosolGeometry.can.fill(WaxPrint.liquidCan(product.code))
        // The can is 5.4 radii tall below the cap.
        WrappedLabel(top: 0.225, radius: 0.5, rim: AerosolGeometry.rim) { p in
          let digits = product.code.filter(\.isNumber)
          p.fill(p.rect(x: -1.7...1.7, y: 5.02...5.8), Self.cream)

          if PrintDetail.showsText(height: size.height) {
            p.text("HS", .condensed, cap: 0.42, at: CGPoint(x: 0, y: 0.92), color: .white, maxWidth: 1.3)
            p.text(digits, .condensed, cap: 1.02, at: CGPoint(x: 0, y: 1.98), color: .white, maxWidth: 1.45)
          }
          if PrintDetail.showsNames(height: size.height) {
            p.fill(p.rect(x: -0.95...0.95, y: 2.74...2.775), .white.opacity(0.8))
            p.text("LIQUID", .small, cap: 0.22, at: CGPoint(x: 0, y: 3.04), color: .white, maxWidth: 1.4)
          }
          if PrintDetail.showsSmallPrint(height: size.height), let band = product.band {
            p.text("\(band.max)/\(band.min)°C", .small, cap: 0.20, at: CGPoint(x: 0, y: 3.48), color: .white, maxWidth: 1.4)
            p.text("125 ml", .small, cap: 0.16, at: CGPoint(x: 0, y: 4.66), color: .white, maxWidth: 1.2)
          }
        }
        .mask(AerosolGeometry.can)
        AerosolGeometry.can.cylinderLit()
        AerosolGeometry.can.stroke(.black.opacity(0.16), lineWidth: line)

        AerosolCap().fill(Self.cream)
        AerosolCap().cylinderLit()
        AerosolCap().stroke(.black.opacity(0.18), lineWidth: line)
      }
      .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
  }
}

// MARK: - TSP powder canister

nonisolated struct PowderCanister: Shape {
  func path(in rect: CGRect) -> Path {
    CylinderSide(left: 0.03, right: 0.97, top: 0.095, bottom: 0.978, rim: 0.016)
      .path(in: rect)
  }
}

/// Flat screw cap and its top face, on the same rim ellipse as the foot.
nonisolated enum PowderCapGeometry {
  static let side = CylinderSide(left: 0.0, right: 1.0, top: 0.024, bottom: 0.105, rim: 0.016)
  static let face = CylinderTop(left: 0.0, right: 1.0, top: 0.024, rim: 0.016)
}

struct GlidePowderGraphic: View {
  let product: WaxProduct

  var body: some View {
    let grade = WaxPrint.glideGrade(product.code)
    let grey = Color(red: 0.50, green: 0.53, blue: 0.57)

    ContainerCanvas(aspect: 0.35, baseline: 0.975) { size in
      let line = size.height * 0.003

      ZStack(alignment: .topLeading) {
        PowderCanister().fill(Color(white: 0.975))
        // The card fades from white into the grade colour.
        PowderCanister().fill(
          LinearGradient(
            stops: [
              .init(color: grade.opacity(0), location: 0.40),
              .init(color: grade.opacity(0.55), location: 0.72),
            ],
            startPoint: .top, endPoint: .bottom))
        // The canister is 5.3 radii tall below the cap.
        WrappedLabel(top: 0.105, radius: 0.47, rim: 0.016) { p in
          p.fill(p.ridge(top: 3.18, depth: 0.46, bottom: 5.6, isBackdrop: true), Color(red: 0.42, green: 0.45, blue: 0.50))
          p.fill(p.ridge(top: 3.30, depth: 0.46, bottom: 5.6), grade)

          if PrintDetail.showsText(height: size.height) {
            let code = PrintedCode.split(product.code)
            let isWide = code.digits.count > 1
            p.text(code.letters, .condensed, cap: 0.60, at: CGPoint(x: isWide ? -0.38 : -0.24, y: 2.24), color: grey, maxWidth: isWide ? 0.92 : 1.02)
            p.text(code.digits, .condensed, cap: 0.60, at: CGPoint(x: isWide ? 0.50 : 0.56, y: 2.24), color: grade, maxWidth: 0.62)
          }
          if PrintDetail.showsNames(height: size.height) {
            p.text("PRO", .wide, cap: 0.17, at: CGPoint(x: 0, y: 1.36), color: grey)
          }
          if PrintDetail.showsSmallPrint(height: size.height), let band = product.band {
            let ink = grade.contrastingTextColor.opacity(0.9)
            p.text("\(band.max)/\(band.min)°C", .small, cap: 0.20, at: CGPoint(x: 0, y: 4.26), color: ink, maxWidth: 1.4)
          }
        }
        .mask(PowderCanister())
        PowderCanister().cylinderLit()
        PowderCanister().stroke(.black.opacity(0.16), lineWidth: line)

        PowderCapGeometry.side.fill(Color(white: 0.985))
        PowderCapGeometry.side.lidLit()
        PowderCapGeometry.side.stroke(.black.opacity(0.18), lineWidth: line)
        PowderCapGeometry.face.fill(LinearGradient(colors: [.white, Color(white: 0.93)], startPoint: .topLeading, endPoint: .bottomTrailing))
        PowderCapGeometry.face.stroke(.black.opacity(0.10), lineWidth: line)
      }
      .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
  }
}

// MARK: - Unified icon

/// One entry point that draws the right container for any product.
struct WaxIcon: View {
  let product: WaxProduct

  var body: some View {
    switch (product.brand, product.seriesCode) {
    case (.rode, "K"):
      RodeKlisterView(product: product)
    case (.rode, _):
      RodeCanGraphic(product: product)

    case (.swix, "VP"):
      WaxCanVPGraphic(product: product)
    case (.swix, "KN"):
      KlisterNeroView(product: product)
    case (.swix, "K"):
      KlisterUniversalView(product: product)
    case (.swix, "KX"):
      // KX20 is a base klister, but it ships in the same tube.
      KlisterCanView(product: product)

    case (.swix, "TS"):
      GlideBlackGraphic(product: product)
    case (.swix, "BP"):
      GlideBasePrepGraphic(product: product)

    default:
      switch product.kind {
      case .klister:
        KlisterCanView(product: product)
      case .glideHot, .glideBase:
        GlideBlockGraphic(product: product)
      case .glideLiquid:
        GlideLiquidGraphic(product: product)
      case .glidePowder:
        GlidePowderGraphic(product: product)
      case .hardwax, .binder:
        WaxCanGraphic(product: product)
      }
    }
  }
}

extension WaxIcon {
  /// Width ÷ height of the container drawn for a product, so layouts can
  /// size a row of mixed containers without guessing.
  static func aspect(for product: WaxProduct) -> CGFloat {
    switch (product.brand, product.seriesCode) {
    case (.rode, "K"): return 0.29
    case (.rode, _): return TinGeometry.aspect
    case (.swix, "KN"), (.swix, "K"), (.swix, "KX"): return 0.33
    case (.swix, "TS"): return 0.67
    case (.swix, "BP"): return 0.40
    case (.swix, "VP"): return TinGeometry.aspect
    default:
      switch product.kind {
      case .klister: return 0.33
      case .glideHot, .glideBase: return 0.55
      case .glideLiquid: return 0.28
      case .glidePowder: return 0.35
      case .hardwax, .binder: return TinGeometry.aspect
      }
    }
  }

  /// Rough real height relative to a 45 g tin, for arranging products on a
  /// shelf. Exact scale would leave the tin tiny next to an aerosol, so the
  /// spread is compressed but the order is kept.
  static func shelfHeight(for product: WaxProduct) -> CGFloat {
    switch product.kind {
    case .hardwax: return 0.78
    case .klister, .binder: return product.brand == .rode ? 1.0 : 0.96
    case .glideHot, .glideBase: return product.seriesCode == "TS" ? 0.74 : 0.9
    case .glideLiquid: return 1.0
    case .glidePowder: return 0.92
    }
  }
}

// MARK: - Previews

#Preview("Gliders") {
  let ids = ["swix.PS6", "swix.PSP", "swix.TS8", "swix.BP77", "swix.HS8L", "swix.TSP7"]
  HStack(alignment: .bottom, spacing: 16) {
    ForEach(ids.compactMap(WaxCatalog.product(withID:))) { WaxIcon(product: $0) }
  }
  .frame(height: 220)
  .padding()
}
