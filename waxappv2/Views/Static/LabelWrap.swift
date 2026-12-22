//
//  LabelWrap.swift
//  waxappv2
//
//  Wraps flat label artwork around the container it is printed on.
//
//  Every label is designed flat, the way a printer would lay it out, and
//  then projected point by point onto its surface: a tin or can (cylinder),
//  a klister tube (round at the shoulder, flat at the crimp) or the front of
//  a pack. Lines, bands and lettering therefore bend, bunch up towards the
//  edges and disappear round the side like real print, stay crisp at any
//  size, and can be turned. It is all plain paths, so widgets can draw it.
//

import CoreText
import SwiftUI
import UIKit

// MARK: - Surfaces

/// Where a flat label ends up on screen. Label coordinates have their origin
/// at the top centre of the printed area, x to the right and y down.
struct LabelSurface {
  /// Points per label unit at the centre of the surface, for line widths.
  let unit: CGFloat
  /// Longest straight piece, in label units, before it has to bend.
  let step: CGFloat
  let project: (CGPoint) -> CGPoint

  /// A cylinder seen slightly from above. One label unit is one radius, so
  /// x is the angle in radians: ±π/2 is the visible front, and `spin` turns
  /// the label. Anything round the back collapses onto the edge.
  static func cylinder(
    center: CGFloat, top: CGFloat, radius: CGFloat, rim: CGFloat, spin: CGFloat = 0
  ) -> LabelSurface {
    LabelSurface(unit: radius, step: 0.14) { p in
      let angle = min(max(p.x + spin, -.pi / 2), .pi / 2)
      return CGPoint(
        x: center + radius * sin(angle),
        y: top + p.y * radius + rim * cos(angle))
    }
  }

  /// A squeezed tube. One unit is half the width of the crimp, where the
  /// tube lies flat; towards the shoulder the same print wraps round a
  /// circle, which is 2/π as wide. `shoulder` and `crimp` are screen heights
  /// and may be either way up.
  static func tube(
    center: CGFloat, crimp: CGFloat, shoulder: CGFloat, halfWidth: CGFloat, rim: CGFloat
  ) -> LabelSurface {
    let top = min(crimp, shoulder)
    let length = abs(shoulder - crimp)
    let crimpOnTop = crimp < shoulder
    return LabelSurface(unit: halfWidth, step: 0.16) { p in
      let y = p.y * halfWidth
      let t = min(max(y / length, 0), 1)
      let round = TubeProfile.roundness(crimpOnTop ? t : 1 - t)
      let half = halfWidth * TubeProfile.halfWidth(crimpOnTop ? t : 1 - t)
      let x = min(max(p.x, -1), 1)
      let across = (1 - round) * x + round * sin(x * .pi / 2)
      return CGPoint(
        x: center + half * across,
        y: top + y + rim * round * cos(x * .pi / 2))
    }
  }

  /// A flat face; one unit is `scale` points.
  static func flat(center: CGFloat, top: CGFloat, scale: CGFloat) -> LabelSurface {
    LabelSurface(unit: scale, step: .infinity) { p in
      CGPoint(x: center + p.x * scale, y: top + p.y * scale)
    }
  }
}

/// How a tube narrows from its flat crimp to its round shoulder.
nonisolated enum TubeProfile {
  /// 0 at the crimp, 1 at the shoulder.
  static func roundness(_ t: CGFloat) -> CGFloat {
    let s = min(max(t * 1.15, 0), 1)
    return 0.12 + 0.88 * s * s * (3 - 2 * s)
  }

  /// Half width relative to the crimp's.
  static func halfWidth(_ t: CGFloat) -> CGFloat { 1 - 0.345 * min(max(t, 0), 1) }
}

extension Path {
  /// The path with every point moved by `transform`, cutting straight lines
  /// into pieces no longer than `step` so they can bend.
  func projected(step: CGFloat, _ transform: (CGPoint) -> CGPoint) -> Path {
    var out = Path()
    var current = CGPoint.zero
    var start = CGPoint.zero

    func line(to end: CGPoint) {
      let distance = hypot(end.x - current.x, end.y - current.y)
      let pieces = step.isFinite ? max(1, Int((distance / step).rounded(.up))) : 1
      for i in 1...pieces {
        let t = CGFloat(i) / CGFloat(pieces)
        out.addLine(to: transform(CGPoint(
          x: current.x + (end.x - current.x) * t, y: current.y + (end.y - current.y) * t)))
      }
      current = end
    }

    func curve(_ pieces: Int, _ point: (CGFloat) -> CGPoint) {
      for i in 1...pieces { out.addLine(to: transform(point(CGFloat(i) / CGFloat(pieces)))) }
      current = point(1)
    }

    forEach { element in
      switch element {
      case .move(let to):
        out.move(to: transform(to))
        current = to
        start = to
      case .line(let to):
        line(to: to)
      case .quadCurve(let to, let c):
        let a = current
        curve(5) { t in
          let u = 1 - t
          return CGPoint(
            x: u * u * a.x + 2 * u * t * c.x + t * t * to.x,
            y: u * u * a.y + 2 * u * t * c.y + t * t * to.y)
        }
      case .curve(let to, let c1, let c2):
        let a = current
        curve(7) { t in
          let u = 1 - t
          let k = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
          return CGPoint(
            x: k.0 * a.x + k.1 * c1.x + k.2 * c2.x + k.3 * to.x,
            y: k.0 * a.y + k.1 * c1.y + k.2 * c2.y + k.3 * to.y)
        }
      case .closeSubpath:
        if current != start { line(to: start) }
        out.closeSubpath()
      }
    }
    return out
  }
}

// MARK: - Lettering

/// The faces the packs are printed in, matched with system ones.
enum LabelFace: Hashable {
  /// Tight and heavy: most codes and colour names.
  case condensed
  /// The tall, thin-stemmed capitals on Pro packs.
  case tall
  /// The broad geometric numerals of the newest Swix packs.
  case wide
  /// Slab-like bold for Rode's name plate.
  case serif
  case small

  fileprivate var font: UIFont {
    switch self {
    case .condensed: return .systemFont(ofSize: 100, weight: .heavy, width: .condensed)
    case .tall: return .systemFont(ofSize: 100, weight: .semibold, width: .compressed)
    case .wide: return .systemFont(ofSize: 100, weight: .bold, width: .expanded)
    case .serif:
      let base = UIFont.systemFont(ofSize: 100, weight: .black)
      return base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: 100) } ?? base
    case .small: return .systemFont(ofSize: 100, weight: .semibold, width: .condensed)
    }
  }
}

enum LabelText {
  private struct Key: Hashable {
    let text: String
    let face: LabelFace
  }

  private static var cache: [Key: Path] = [:]

  /// Outlines of `text`, one unit of cap height tall, centred on the origin.
  static func outline(_ text: String, face: LabelFace) -> Path {
    let key = Key(text: text, face: face)
    if let hit = cache[key] { return hit }

    let font = face.font
    let line = CTLineCreateWithAttributedString(
      NSAttributedString(string: text, attributes: [.font: font]))
    let glyphs = CGMutablePath()
    for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
      let attributes = CTRunGetAttributes(run) as NSDictionary
      guard let runFont = attributes[kCTFontAttributeName as String] else { continue }
      let ctFont = runFont as! CTFont
      for index in 0..<CTRunGetGlyphCount(run) {
        var glyph = CGGlyph()
        var position = CGPoint.zero
        CTRunGetGlyphs(run, CFRange(location: index, length: 1), &glyph)
        CTRunGetPositions(run, CFRange(location: index, length: 1), &position)
        if let outline = CTFontCreatePathForGlyph(ctFont, glyph, nil) {
          glyphs.addPath(outline, transform: CGAffineTransform(translationX: position.x, y: position.y))
        }
      }
    }

    let cap = font.capHeight
    let box = glyphs.boundingBoxOfPath
    let path = Path(glyphs).applying(
      CGAffineTransform(scaleX: 1 / cap, y: -1 / cap)
        .translatedBy(x: -(box.isNull ? 0 : box.midX), y: -cap / 2))
    cache[key] = path
    return path
  }
}

// MARK: - Pictograms

/// The small drawings printed on the packs, as outlines so they wrap too.
enum LabelPictogram {
  /// Cross-country skier in full stride, in a unit square centred on 0.
  static let skier: Path = {
    func strokes(_ lines: [[CGPoint]], width: CGFloat) -> Path {
      var path = Path()
      for points in lines { path.addLines(points) }
      return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x - 0.5, y: y - 0.5) }

    var path = Path()
    path.addEllipse(in: CGRect(x: 0.085, y: -0.49, width: 0.15, height: 0.17))
    path.addPath(strokes([[p(0.60, 0.24), p(0.45, 0.52)]], width: 0.145))
    path.addPath(strokes([
      [p(0.45, 0.53), p(0.62, 0.66), p(0.55, 0.90)],
      [p(0.44, 0.54), p(0.33, 0.70), p(0.13, 0.83)],
    ], width: 0.085))
    path.addPath(strokes([
      [p(0.61, 0.25), p(0.75, 0.40), p(0.86, 0.33)],
      [p(0.58, 0.26), p(0.42, 0.34), p(0.27, 0.46)],
    ], width: 0.062))
    path.addPath(strokes([
      [p(0.86, 0.33), p(0.70, 0.93)],
      [p(0.27, 0.46), p(0.02, 0.80)],
      [p(0.30, 0.955), p(0.94, 0.955), p(1.02, 0.90)],
      [p(0.00, 0.92), p(0.26, 0.80)],
    ], width: 0.030))
    return path
  }()

  /// Rode's eight-armed snowflake, radius 1, as strokes to be filled.
  static func snowflake(weight: CGFloat = 0.15) -> Path {
    var arms = Path()
    for index in 0..<8 {
      let turn = CGAffineTransform(rotationAngle: CGFloat(index) * .pi / 4)
      var arm = Path()
      arm.addLines([CGPoint(x: 0, y: -0.10), CGPoint(x: 0, y: -0.96)])
      let reach: CGFloat = index.isMultiple(of: 2) ? 0.27 : 0.21
      for root in [0.42, 0.64] as [CGFloat] {
        arm.addLines([
          CGPoint(x: -reach, y: -root - reach), CGPoint(x: 0, y: -root), CGPoint(x: reach, y: -root - reach),
        ])
      }
      arms.addPath(arm.applying(turn))
    }
    return arms.strokedPath(StrokeStyle(lineWidth: weight, lineCap: .butt, lineJoin: .miter))
  }

  /// The six-petalled crystal printed beside a temperature.
  static let crystal: Path = {
    var path = Path()
    for index in 0..<3 {
      let angle = CGFloat(index) * .pi / 3 + .pi / 2
      let end = CGPoint(x: cos(angle) * 0.5, y: sin(angle) * 0.5)
      path.addLines([CGPoint(x: -end.x, y: -end.y), end])
    }
    return path.strokedPath(StrokeStyle(lineWidth: 0.16, lineCap: .round))
  }()

  /// The hexagon that stands for old, rounded snow.
  static let oldSnow: Path = {
    var path = Path()
    let corners = (0..<6).map { index -> CGPoint in
      let angle = CGFloat(index) * .pi / 3 + .pi / 6
      return CGPoint(x: cos(angle) * 0.42, y: sin(angle) * 0.42)
    }
    path.addLines(corners)
    path.closeSubpath()
    return path.strokedPath(StrokeStyle(lineWidth: 0.16, lineJoin: .round))
  }()
}

// MARK: - Printing

/// Prints onto a surface. All positions and sizes are in label units.
struct LabelPrinter {
  var context: GraphicsContext
  let surface: LabelSurface

  func onSurface(_ path: Path) -> Path { path.projected(step: surface.step, surface.project) }

  func fill(_ path: Path, _ color: Color) {
    context.fill(onSurface(path), with: .color(color))
  }

  func fill(_ path: Path, _ shading: GraphicsContext.Shading) {
    context.fill(onSurface(path), with: shading)
  }

  /// The line is stroked flat and then wrapped, so it thins at the edges.
  func stroke(_ path: Path, _ color: Color, width: CGFloat) {
    fill(path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)), color)
  }

  func rect(x: ClosedRange<CGFloat>, y: ClosedRange<CGFloat>, corner: CGFloat = 0) -> Path {
    let box = CGRect(
      x: x.lowerBound, y: y.lowerBound,
      width: x.upperBound - x.lowerBound, height: y.upperBound - y.lowerBound)
    return corner > 0 ? Path(roundedRect: box, cornerRadius: corner, style: .continuous) : Path(box)
  }

  /// A straight band of the given thickness through `point`.
  func band(through point: CGPoint, angle: Angle, thickness: CGFloat, length: CGFloat = 9) -> Path {
    Path(CGRect(x: -length / 2, y: -thickness / 2, width: length, height: thickness))
      .applying(CGAffineTransform(translationX: point.x, y: point.y).rotated(by: angle.radians))
  }

  enum Anchor { case leading, center, trailing }

  /// Lettering `cap` units tall, shrunk to fit `maxWidth`.
  func text(
    _ text: String, _ face: LabelFace, cap: CGFloat, at point: CGPoint,
    color: Color, angle: Angle = .zero, slant: CGFloat = 0,
    maxWidth: CGFloat = .infinity, anchor: Anchor = .center,
    outline: Color? = nil, outlineWidth: CGFloat = 0.05
  ) {
    let glyphs = LabelText.outline(text, face: face)
    let width = glyphs.boundingRect.width * cap
    guard width > 0 else { return }
    let size = cap * min(1, maxWidth / width)
    let fitted = glyphs.boundingRect.width * size
    let shift: CGFloat
    switch anchor {
    case .leading: shift = fitted / 2
    case .center: shift = 0
    case .trailing: shift = -fitted / 2
    }

    var transform = CGAffineTransform(translationX: point.x, y: point.y)
    transform = transform.rotated(by: angle.radians)
    transform = transform.translatedBy(x: shift, y: 0)
    transform = transform.scaledBy(x: size, y: size)
    if slant != 0 {
      transform = CGAffineTransform(a: 1, b: 0, c: -slant, d: 1, tx: 0, ty: 0).concatenating(transform)
    }
    let placed = glyphs.applying(transform)
    if let outline { stroke(placed, outline, width: outlineWidth) }
    fill(placed, color)
  }

  func pictogram(_ path: Path, at point: CGPoint, size: CGFloat, color: Color) {
    fill(
      path.applying(CGAffineTransform(translationX: point.x, y: point.y).scaledBy(x: size, y: size)),
      color)
  }
}
