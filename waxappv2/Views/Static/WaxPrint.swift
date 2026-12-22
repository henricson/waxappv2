//
//  WaxPrint.swift
//  waxappv2
//
//  The colours printed on each pack, measured from current packshots.
//
//  Many packs carry two or three colours that identify the wax as much as
//  the main one does: V45 is magenta with a blue band, V55 red with a
//  violet one, Rode P36 has a blue snowflake and a red plate over a green
//  foot. Each is listed on its own instead of being derived from one hue.
//

import SwiftUI

enum WaxPrint {

  // MARK: - Swix V

  struct VTin {
    var body: Color
    var band: Color
    /// The skier, printed on the body.
    var ink: Color = .white
    /// Print on the band.
    var bandInk: Color = .white
  }

  static func vTin(_ code: String) -> VTin {
    switch code {
    case "V05": return VTin(body: .ink("#F6F5F2"), band: .ink("#21201F"), ink: .ink("#21201F"))
    case "V20": return VTin(body: .ink("#66B321"), band: .ink("#D3E4B4"), bandInk: .ink("#3F7A10"))
    case "V30": return VTin(body: .ink("#0390F6"), band: .ink("#0261C4"))
    case "V40": return VTin(body: .ink("#2438E0"), band: .ink("#8A24D8"))
    case "V45": return VTin(body: .ink("#D92A96"), band: .ink("#4590F0"))
    case "V50": return VTin(body: .ink("#5B1D6E"), band: .ink("#BFB4C2"), bandInk: .ink("#3D124B"))
    case "V55": return VTin(body: .ink("#E62420"), band: .ink("#C13A9C"))
    default: return VTin(body: .ink("#F0401B"), band: .ink("#BDBAB8"), bandInk: .ink("#C21A05"))
    }
  }

  // MARK: - Swix VP

  static func vpGrade(_ code: String) -> Color {
    switch code {
    case "VP30": return .ink("#35A7EE")
    case "VP40": return .ink("#2B86E3")
    case "VP45": return .ink("#7D68E8")
    case "VP50": return .ink("#B07CEB")
    case "VP55": return .ink("#9A4FD0")
    case "VP60": return .ink("#CB3BA6")
    case "VP65": return .ink("#EE2A2C")
    default: return .ink("#F7B731")
    }
  }

  // MARK: - Rode tins

  struct RodeTin {
    var flake: Color
    var plate: Color
    var foot: Color
    var footInk: Color = .white
  }

  static func rodeTin(_ code: String) -> RodeTin {
    let red = Color.ink("#F0122E")
    let black = Color.ink("#1B181A")
    switch code {
    case "P10":
      return RodeTin(flake: black, plate: black, foot: .ink("#4E484C"))
    case "P15":
      return RodeTin(flake: .ink("#2B0CB8"), plate: red, foot: .ink("#03A262"))
    case "P20":
      return RodeTin(flake: .ink("#3312B4"), plate: red, foot: .ink("#0A7F4E"))
    case "P28":
      return RodeTin(flake: .ink("#401FBB"), plate: red, foot: .ink("#401FBB"))
    case "P30":
      return RodeTin(flake: .ink("#24084E"), plate: red, foot: .ink("#36109E"))
    case "P32":
      return RodeTin(flake: .ink("#12AFF8"), plate: red, foot: .ink("#12AFF8"), footInk: .ink("#160C66"))
    case "P34":
      return RodeTin(flake: black, plate: black, foot: .ink("#3A0C74"))
    case "P36":
      return RodeTin(flake: .ink("#4023B6"), plate: red, foot: .ink("#0B8A5B"))
    case "P38":
      return RodeTin(flake: .ink("#1DB2EA"), plate: red, foot: .ink("#5A0F80"))
    case "P40":
      return RodeTin(flake: .ink("#3E21AE"), plate: red, foot: .ink("#A90A96"))
    case "P42":
      return RodeTin(flake: .ink("#FA1238"), plate: .ink("#B316C4"), foot: .ink("#FA1238"))
    case "P46":
      return RodeTin(flake: .ink("#3C2DB6"), plate: red, foot: .ink("#3C2DB6"))
    case "P50":
      return RodeTin(flake: .ink("#049569"), plate: red, foot: .ink("#F7082F"))
    case "P52":
      return RodeTin(flake: .ink("#FC102E"), plate: .ink("#2B1CB0"), foot: .ink("#FC102E"))
    case "P60":
      return RodeTin(flake: .ink("#F4343F"), plate: .ink("#F4343F"), foot: .ink("#F9AE2C"), footInk: .ink("#D9201F"))
    default:
      return RodeTin(flake: black, plate: black, foot: .ink("#262627"))
    }
  }

  // MARK: - Swix klister

  struct KXTube {
    var tube: Color
    var cross: Color
    var ink: Color = .white
  }

  static func kxTube(_ code: String) -> KXTube {
    switch code {
    case "KX20": return KXTube(tube: .ink("#4FA832"), cross: .ink("#8BD46E"))
    case "KX30": return KXTube(tube: .ink("#078AFE"), cross: .ink("#2226C1"))
    case "KX35N": return KXTube(tube: .ink("#2C5AF6"), cross: .ink("#B02BE2"))
    case "KX40S": return KXTube(tube: .ink("#ACB0B5"), cross: .ink("#6B2A7E"), ink: .ink("#4F1B5F"))
    case "KX45N": return KXTube(tube: .ink("#BC6DEA"), cross: .ink("#0EB3D6"))
    case "KX55": return KXTube(tube: .ink("#FD0778"), cross: .ink("#FF7A1F"))
    case "KX65": return KXTube(tube: .ink("#E42F20"), cross: .ink("#F58A80"))
    default: return KXTube(tube: .ink("#E02C1A"), cross: .ink("#F3BE12"))
    }
  }

  struct NeroTube {
    var rising: Color
    var falling: Color
    static let ink = Color.ink("#EE2B22")
  }

  static func neroTube(_ code: String) -> NeroTube {
    code == "KN44"
      ? NeroTube(rising: .ink("#2F6CEB"), falling: .ink("#E3262B"))
      : NeroTube(rising: .ink("#4FC4EC"), falling: .ink("#C56BDB"))
  }

  /// K21S is brushed silver, K22 nearly white; both have red and blue print.
  static func universalFoil(_ code: String) -> Color {
    code == "K21S" ? .ink("#B7BBC0") : .ink("#DDE0E3")
  }
  static let universalRed = Color.ink("#E42C22")
  static let universalBlue = Color.ink("#3F74C8")

  // MARK: - Rode klister

  struct RodeTube {
    var body: Color
    var flake: Color
    /// Print on the label band.
    var ink: Color
    var label: Color = Color(white: 0.97)
    var crimp: Color = Color(white: 0.96)
  }

  static func rodeTube(_ code: String) -> RodeTube {
    let blue = Color.ink("#2F6FD6")
    switch code {
    case "K10": return RodeTube(body: .ink("#0C7CDE"), flake: .ink("#1C2C96"), ink: .ink("#24309B"))
    case "K20": return RodeTube(body: .ink("#3429B4"), flake: .ink("#5C93EA"), ink: .ink("#2A2093"))
    case "K30": return RodeTube(body: .ink("#AF0A6F"), flake: .ink("#3F55CE"), ink: .ink("#8E0A5C"))
    case "K36": return RodeTube(body: .ink("#F80A6E"), flake: .ink("#3450C6"), ink: .ink("#C2044F"))
    case "K40": return RodeTube(body: .ink("#EE0C28"), flake: blue, ink: .ink("#D0061F"))
    case "K46": return RodeTube(body: .ink("#B00A34"), flake: .ink("#345ACB"), ink: .ink("#8A0A26"))
    case "K50": return RodeTube(body: .ink("#4B8A97"), flake: .ink("#2F72C4"), ink: .ink("#2F72C4"))
    case "K52": return RodeTube(body: .ink("#63BBE2"), flake: .ink("#2C7FCC"), ink: .ink("#2A66BC"))
    case "K60": return RodeTube(body: .ink("#F1DA08"), flake: .ink("#2A2E9C"), ink: .ink("#2A2E9C"))
    case "K70": return RodeTube(body: .ink("#F88C26"), flake: .ink("#2A44BC"), ink: .ink("#F07C18"))
    case "K76": return RodeTube(body: .ink("#6FC0EC"), flake: .white, ink: .ink("#E2203A"))
    case "K80": return RodeTube(body: .ink("#CB8D68"), flake: blue, ink: .ink("#B87650"))
    default:
      return RodeTube(
        body: .ink("#262429"), flake: .ink("#F5CE2C"), ink: .ink("#262429"),
        label: .ink("#E9DB3A"), crimp: .ink("#C9CB34"))
    }
  }

  // MARK: - Pro by Swix glide

  /// The grade colour shared by PS, HS, TS and TSP.
  static func glideGrade(_ code: String) -> Color {
    let digits = code.filter(\.isNumber)
    switch digits {
    case "5": return .ink("#0298A6")
    case "6": return .ink("#0277CE")
    case "7": return .ink("#CC63CF")
    case "8": return .ink("#D3172E")
    case "10": return .ink("#FBE104")
    default: return .ink("#169A55")  // Polar
    }
  }

  /// The HS aerosols are printed in their own, slightly different shades.
  static func liquidCan(_ code: String) -> Color {
    switch code {
    case "HS6L": return .ink("#0593D2")
    case "HS7L": return .ink("#B36C98")
    case "HS8L": return .ink("#F40B13")
    default: return .ink("#F5CC05")
    }
  }

  struct BasePrep {
    var body: Color
    var code: Color
    /// "BASEPREP" has a colour of its own.
    var second: Color
  }

  static func basePrep(_ code: String) -> BasePrep {
    switch code {
    case "BP77": return BasePrep(body: .ink("#A257A8"), code: .white, second: .ink("#FFC08A"))
    case "BP88": return BasePrep(body: .ink("#D81A10"), code: .ink("#1A1414"), second: .white)
    default: return BasePrep(body: .ink("#FDDF07"), code: .ink("#E4031A"), second: .ink("#1A1414"))
    }
  }

  // MARK: - Printed names

  /// The colour name on the pack, in the language it is printed in.
  static func name(_ product: WaxProduct) -> String? {
    (product.brand == .rode ? rodeNames : swixNames)[product.code]
  }

  private static let swixNames = [
    "V05": "POLAR", "V20": "GREEN", "V30": "BLUE", "V40": "BLUE EXTRA", "V45": "VIOLET SPECIAL",
    "V50": "VIOLET", "V55": "RED SPECIAL", "V60": "RED SILVER",
    "K21S": "UNIVERSAL", "K22": "UNIVERSAL", "KN33": "NERO", "KN44": "NERO",
    "KX20": "BASE", "KX30": "BLUE ICE", "KX35N": "BLUE EXTRA", "KX40S": "SILVER", "KX45N": "VIOLET SPECIAL",
    "KX55": "VIOLET EXTRA", "KX65": "RED WET", "KX75": "RED EXTRA WET",
    "BP77": "COLD", "BP88": "BASE", "BP99": "WARM",
  ]

  private static let rodeNames = [
    "P10": "ALASKA", "P15": "GREEN SPECIAL", "P20": "GREEN", "P28": "SUPER WEISS", "P30": "BLUE I",
    "P32": "BLUE SUPER", "P34": "BLUE II", "P36": "BLUE MULTIGRADE", "P38": "SUPER EXTRA", "P40": "VIOLET",
    "P42": "VIOLA EXTRA", "P46": "VIOLA MULTIGRADE", "P50": "ROSSA", "P52": "ROT EXTRA", "P60": "YELLOW",
    "P70": "BLACK BASE",
    "K10": "BLUE SPECIAL", "K20": "BLUE", "K30": "VIOLET", "K36": "VIOLET SPECIAL", "K40": "ROSSA",
    "K46": "ROSSA SPECIAL", "K50": "SILVER", "K52": "SILVER EXTRA", "K60": "GIALLA", "K70": "UNIVERSAL",
    "K76": "MULTIGRADE", "K80": "NERA", "K90": "CHOLA",
  ]

  // MARK: - Printed temperatures

  /// "-1/-7°C", as printed at the foot of a tin, for new and for old snow.
  static func temperatures(_ product: WaxProduct) -> (new: String?, old: String?) {
    func text(_ range: TempRangeC?) -> String? {
      guard let range else { return nil }
      return range.width == 0 ? "\(range.min)°C" : "\(range.max)/\(range.min)°C"
    }
    if let band = product.band { return (text(band), nil) }
    let new = product.combinedRange(for: .newFallen) ?? product.combinedRange(for: .moistNewFallen)
    let old = [SnowType.oldGrained, .transformedMoistFine, .frozenCorn, .wetCorn, .veryWetCorn]
      .lazy.compactMap { product.combinedRange(for: $0) }.first
    return (text(new), text(old))
  }
}

extension Color {
  /// A print colour given as a literal hex string.
  static func ink(_ hex: String) -> Color { Color(hex: hex) ?? .gray }
}
