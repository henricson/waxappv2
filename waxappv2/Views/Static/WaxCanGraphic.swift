//
//  WaxCanGraphic.swift
//  waxappv2
//
//  Hard-wax tins, drawn from the manufacturers' packshots.
//
//  Swix V-line:  grade-colour tin, white snap lid, and the
//                signature band rising diagonally across the body, with the
//                product code set along it and a skier pictogram.
//  Swix VP-line: black tin and black lid, a large grey "VP" over the grade
//                digits, and a grade-colour mountain ridge round the foot.
//  Rode:         white lid, a white printed panel framed top and bottom by
//                the grade colour, and the big Rode snowflake in its own colour.
//
//  A 45 g tin is about 47 mm across and 70 mm tall with its lid on, so all
//  three are drawn at that 2:3 proportion. Brand wordmarks are left off on
//  purpose — a faux logo reads as a knock-off — but product codes are
//  printed once the tin is large enough to read them.
//

import SwiftUI

// MARK: - Geometry

nonisolated enum TinGeometry {
  static let aspect: CGFloat = 0.67

  /// Half-height of every rim ellipse: how far we look down onto the tin.
  static let rim: CGFloat = 0.026

  // Lid: centre line of the top ellipse, and the skirt's lower rim.
  static let lidTop: CGFloat = 0.040
  static let lidBottom: CGFloat = 0.180
  static let lidLeft: CGFloat = 0.060
  static let lidRight: CGFloat = 0.940

  // The body is a touch narrower than the lid, which snaps over it.
  static let bodyTop: CGFloat = 0.170
  static let bodyBottom: CGFloat = 0.960
  static let bodyLeft: CGFloat = 0.095
  static let bodyRight: CGFloat = 0.905

  /// The printable side of the body, for laying out bands and print.
  static func bodyRect(in size: CGSize) -> CGRect {
    CGRect(
      x: bodyLeft * size.width, y: bodyTop * size.height,
      width: (bodyRight - bodyLeft) * size.width,
      height: (bodyBottom - bodyTop) * size.height)
  }

  static let lidSide = CylinderSide(left: lidLeft, right: lidRight, top: lidTop, bottom: lidBottom, rim: rim)
  static let lidFace = CylinderTop(left: lidLeft, right: lidRight, top: lidTop, rim: rim)
}

/// The can body: a cylinder whose foot curves away from the eye on the same
/// ellipse as the lid rim.
nonisolated struct TinBody: Shape {
  func path(in rect: CGRect) -> Path {
    CylinderSide(
      left: TinGeometry.bodyLeft, right: TinGeometry.bodyRight,
      top: TinGeometry.bodyTop, bottom: TinGeometry.bodyBottom, rim: TinGeometry.rim
    ).path(in: rect)
  }
}

// MARK: - Shared tin

/// Lid, body silhouette and lighting shared by every tin; `print` is the
/// label artwork, laid out in the body's own coordinate space.
private struct Tin<Print: View>: View {
  var bodyColor: Color
  var lidColor: Color
  @ViewBuilder var print: (CGRect, CGFloat) -> Print

  var body: some View {
    ContainerCanvas(aspect: TinGeometry.aspect, baseline: 0.945) { size in
      let line = size.height * 0.004
      let body = TinGeometry.bodyRect(in: size)
      let isLightLid = lidColor.isLight

      ZStack(alignment: .topLeading) {
        TinBody().fill(bodyColor)

        print(body, size.height)
          .frame(width: size.width, height: size.height, alignment: .topLeading)
          .mask(TinBody())

        // Shading over the print, so the label curves with the tin.
        TinBody().cylinderLit()

        TinBody().stroke(.black.opacity(0.20), lineWidth: line)

        // Lid skirt, then the face you look down on.
        TinGeometry.lidSide.fill(lidColor)
        TinGeometry.lidSide.lidLit()
        TinGeometry.lidSide.stroke(.black.opacity(0.18), lineWidth: line)

        TinGeometry.lidFace
          .fill(
            LinearGradient(
              colors: isLightLid
                ? [.white, Color(white: 0.93)]
                : [lidColor.opacity(0.75), lidColor],
              startPoint: .topLeading, endPoint: .bottomTrailing))
        TinGeometry.lidFace
          .stroke(isLightLid ? Color.black.opacity(0.10) : Color.white.opacity(0.18), lineWidth: line)
      }
      .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
  }
}

/// A label wrapped round the tin's body, which is 2.91 radii tall.
private func tinLabel(_ print: @escaping (LabelPrinter) -> Void) -> WrappedLabel {
  WrappedLabel(
    top: TinGeometry.bodyTop, radius: (TinGeometry.bodyRight - TinGeometry.bodyLeft) / 2,
    rim: TinGeometry.rim, print: print)
}

// MARK: - Swix V tin

struct WaxCanGraphic: View {
  let product: WaxProduct

  var body: some View {
    let look = WaxPrint.vTin(product.code)
    Tin(bodyColor: look.body, lidColor: .white) { _, height in
      tinLabel { p in
        // The band climbs from low on the left to high on the right.
        let slope = Angle.degrees(-34)
        let middle = CGPoint(x: 0, y: 1.50)
        p.fill(p.band(through: middle, angle: slope, thickness: 0.60, length: 6), look.band)

        if PrintDetail.showsText(height: height) {
          p.text(
            product.code, .condensed, cap: 0.42, at: middle, color: look.bandInk,
            angle: slope, slant: 0.14, maxWidth: 1.7)
          p.pictogram(LabelPictogram.skier, at: CGPoint(x: 0.62, y: 2.16), size: 0.74, color: look.ink)
        }
        if PrintDetail.showsNames(height: height), let name = WaxPrint.name(product) {
          p.text(name, .small, cap: 0.155, at: CGPoint(x: -0.92, y: 0.46), color: look.ink, maxWidth: 1.5, anchor: .leading)
          p.fill(p.rect(x: -0.92...0.30, y: 0.62...0.645), look.ink.opacity(0.7))
        }
        if PrintDetail.showsSmallPrint(height: height) {
          p.temperatures(product, y: 2.74, color: look.ink, shift: 0.06)
        }
      }
    }
  }
}

// MARK: - Swix VP tin

struct WaxCanVPGraphic: View {
  let product: WaxProduct

  var body: some View {
    let grade = WaxPrint.vpGrade(product.code)
    Tin(bodyColor: Color(white: 0.10), lidColor: Color(white: 0.13)) { _, height in
      tinLabel { p in
        p.fill(p.ridge(top: 1.98, depth: 0.34, bottom: 3.2, isBackdrop: true), Color(white: 0.30))
        p.fill(p.ridge(top: 2.12, depth: 0.34, bottom: 3.2), grade)

        if PrintDetail.showsText(height: height) {
          let code = PrintedCode.split(product.code)
          p.text(code.letters, .condensed, cap: 0.60, at: CGPoint(x: -0.43, y: 1.20), color: Color(white: 0.60), maxWidth: 0.80)
          p.text(code.digits, .condensed, cap: 0.60, at: CGPoint(x: 0.43, y: 1.20), color: grade, maxWidth: 0.80)
        }
        if PrintDetail.showsNames(height: height) {
          p.fill(p.rect(x: -0.84...0.84, y: 1.62...1.65), grade)
        }
        if PrintDetail.showsSmallPrint(height: height) {
          p.temperatures(product, y: 2.72, color: grade.contrastingTextColor.opacity(0.85))
        }
      }
    }
  }
}

// MARK: - Rode tin

struct RodeCanGraphic: View {
  let product: WaxProduct

  var body: some View {
    let look = WaxPrint.rodeTin(product.code)
    Tin(bodyColor: Color(white: 0.97), lidColor: Color(white: 0.97)) { _, height in
      tinLabel { p in
        // The grade colour is a deep band round the foot.
        p.fill(p.rect(x: -1.7...1.7, y: 2.06...3.2), look.foot)

        let middle = CGPoint(x: 0, y: 1.10)
        p.pictogram(LabelPictogram.snowflake(weight: 0.17), at: middle, size: 0.80, color: look.flake)

        // The plate across the snowflake carries the code.
        if PrintDetail.showsFineDetail(height: height) {
          p.fill(p.rect(x: -0.86...0.86, y: 0.80...1.40, corner: 0.30), Color(white: 0.97))
          p.fill(p.rect(x: -0.80...0.80, y: 0.86...1.34, corner: 0.24), look.plate)
        }
        if PrintDetail.showsText(height: height) {
          p.text(product.code, .condensed, cap: 0.30, at: middle, color: .white, maxWidth: 1.2)
        }
        if PrintDetail.showsNames(height: height), let name = WaxPrint.name(product) {
          let isLarge = PrintDetail.showsSmallPrint(height: height)
          p.text(name, .small, cap: 0.17, at: CGPoint(x: 0, y: isLarge ? 2.32 : 2.45), color: look.footInk, maxWidth: 1.6)
          if isLarge { p.temperatures(product, y: 2.68, color: look.footInk) }
        }
      }
    }
  }
}

// MARK: - Previews

#Preview("Tins") {
  let ids = ["swix.V20", "swix.V45", "swix.VP45", "rode.P36", "rode.P50"]
  HStack(alignment: .bottom, spacing: 16) {
    ForEach(ids.compactMap(WaxCatalog.product(withID:))) { WaxIcon(product: $0) }
  }
  .frame(height: 200)
  .padding()
}
