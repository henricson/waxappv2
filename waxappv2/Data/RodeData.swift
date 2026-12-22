//
//  RodeData.swift
//  waxappv2
//
//  Rode kick wax and klister catalogue.
//
//  Rode publishes two columns for most hard waxes: a drier "Southern Europe"
//  band and a wetter "Northern Europe" band. As with Swix, the same wax covers
//  a colder, wider band once the snow has transformed, so the dry column maps
//  to falling/new snow and the wet column to fine-grained and old snow.
//
//  Sources:
//  - https://www.webcyclery.com/product/rode-kick-waxes-1444.htm
//  - https://www.webcyclery.com/product/rode-klisters-1449.htm
//  - https://www.skiwax.eu (per-product confirmation for the Multigrade line)
//  - https://skiwax.ca/collections/rode-standard-klisters (klister tube colours)
//

import Foundation

// MARK: - Series

nonisolated let rodeSeries: [WaxSeries] = [
  WaxSeries(
    brand: .rode, code: "P", domain: .grip,
    nameKey: "Series_Rode_P_Name", blurbKey: "Series_Rode_P_Blurb",
    isDefaultOn: false, isAdvanced: false
  ),
  WaxSeries(
    brand: .rode, code: "PMG", domain: .grip,
    nameKey: "Series_Rode_PMG_Name", blurbKey: "Series_Rode_PMG_Blurb",
    isDefaultOn: false, isAdvanced: false
  ),
  WaxSeries(
    brand: .rode, code: "K", domain: .grip,
    nameKey: "Series_Rode_K_Name", blurbKey: "Series_Rode_K_Blurb",
    isDefaultOn: false, isAdvanced: false
  ),
]

// MARK: - Hard waxes

nonisolated let rodeGripWaxes: [WaxProduct] = [

  // ===== P line — hard wax =====

  WaxProduct(
    brand: .rode, code: "P10", nameKey: "Wax_RodeP10_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-22, -15)],
      .fineGrained: [TempRangeC(-22, -15)],
      .oldGrained: [TempRangeC(-25, -15)],
    ],
    notesKey: "Wax_RodeP10_Notes",
    primaryColor: "#6A6468", secondaryColor: "#1B181A"
  ),

  WaxProduct(
    brand: .rode, code: "P15", nameKey: "Wax_RodeP15_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-30, -10)],
      .fineGrained: [TempRangeC(-30, -10)],
      .oldGrained: [TempRangeC(-30, -12)],
    ],
    primaryColor: "#03A262", secondaryColor: "#2B0CB8"
  ),

  WaxProduct(
    brand: .rode, code: "P20", nameKey: "Wax_RodeP20_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-10, -4)],
      .fineGrained: [TempRangeC(-15, -7)],
      .oldGrained: [TempRangeC(-15, -7)],
    ],
    primaryColor: "#0A7F4E", secondaryColor: "#3312B4"
  ),

  WaxProduct(
    brand: .rode, code: "P30", nameKey: "Wax_RodeP30_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-6, -2)],
      .fineGrained: [TempRangeC(-8, -3)],
      .oldGrained: [TempRangeC(-8, -3)],
    ],
    primaryColor: "#36109E", secondaryColor: "#24084E"
  ),

  WaxProduct(
    brand: .rode, code: "P32", nameKey: "Wax_RodeP32_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-3, -1)],
      .fineGrained: [TempRangeC(-10, -3)],
      .oldGrained: [TempRangeC(-10, -3)],
    ],
    primaryColor: "#12AFF8", secondaryColor: "#12AFF8"
  ),

  WaxProduct(
    brand: .rode, code: "P34", nameKey: "Wax_RodeP34_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-8, -2)],
      .fineGrained: [TempRangeC(-10, -3)],
      .oldGrained: [TempRangeC(-10, -3)],
    ],
    primaryColor: "#3A0C74", secondaryColor: "#1B181A"
  ),

  WaxProduct(
    brand: .rode, code: "P28", nameKey: "Wax_RodeP28_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-4, -1)],
      .fineGrained: [TempRangeC(-7, -3)],
      .oldGrained: [TempRangeC(-7, -3)],
    ],
    primaryColor: "#401FBB", secondaryColor: "#401FBB"
  ),

  WaxProduct(
    brand: .rode, code: "P40", nameKey: "Wax_RodeP40_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 0)],
      .moistFineGrained: [TempRangeC(-4, -2)],
      .oldGrained: [TempRangeC(-4, -2)],
    ],
    primaryColor: "#A90A96", secondaryColor: "#3E21AE"
  ),

  WaxProduct(
    brand: .rode, code: "P42", nameKey: "Wax_RodeP42_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 1)],
      .moistFineGrained: [TempRangeC(-3, 0)],
      .transformedMoistFine: [TempRangeC(-3, 0)],
    ],
    primaryColor: "#FA1238", secondaryColor: "#FA1238"
  ),

  WaxProduct(
    brand: .rode, code: "P50", nameKey: "Wax_RodeP50_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 3)],
      .transformedMoistFine: [TempRangeC(0, 2)],
    ],
    primaryColor: "#F7082F", secondaryColor: "#049569"
  ),

  WaxProduct(
    brand: .rode, code: "P52", nameKey: "Wax_RodeP52_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 2)],
      .moistFineGrained: [TempRangeC(-1, 1)],
      .transformedMoistFine: [TempRangeC(-1, 1)],
    ],
    primaryColor: "#FC102E", secondaryColor: "#FC102E"
  ),

  WaxProduct(
    brand: .rode, code: "P60", nameKey: "Wax_RodeP60_Name", seriesCode: "P", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(1, 4)],
      .transformedMoistFine: [TempRangeC(1, 4)],
    ],
    primaryColor: "#F9AE2C", secondaryColor: "#F4343F"
  ),

  WaxProduct(
    brand: .rode, code: "P70", nameKey: "Wax_RodeP70_Name", seriesCode: "P", kind: .binder,
    ranges: [
      .newFallen: [TempRangeC(-20, -2)],
      .fineGrained: [TempRangeC(-20, -2)],
      .oldGrained: [TempRangeC(-20, -2)],
      .moistFineGrained: [TempRangeC(-20, -2)],
    ],
    notesKey: "Wax_RodeP70_Notes",
    primaryColor: "#4A474A", secondaryColor: "#F1733B"
  ),

  // ===== Multigrade hard waxes =====

  WaxProduct(
    brand: .rode, code: "P36", nameKey: "Wax_RodeP36_Name", seriesCode: "PMG", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-7, -3)],
      .fineGrained: [TempRangeC(-12, -5)],
      .oldGrained: [TempRangeC(-12, -5)],
    ],
    notesKey: "Wax_RodeMultigrade_Notes",
    primaryColor: "#0B8A5B", secondaryColor: "#4023B6"
  ),

  WaxProduct(
    brand: .rode, code: "P38", nameKey: "Wax_RodeP38_Name", seriesCode: "PMG", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-5, -1)],
      .fineGrained: [TempRangeC(-10, -3)],
      .oldGrained: [TempRangeC(-10, -3)],
    ],
    notesKey: "Wax_RodeMultigrade_Notes",
    primaryColor: "#5A0F80", secondaryColor: "#1DB2EA"
  ),

  WaxProduct(
    brand: .rode, code: "P46", nameKey: "Wax_RodeP46_Name", seriesCode: "PMG", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(-2, 0)],
      .moistFineGrained: [TempRangeC(-5, -3)],
      .oldGrained: [TempRangeC(-5, -3)],
    ],
    notesKey: "Wax_RodeMultigrade_Notes",
    primaryColor: "#3C2DB6", secondaryColor: "#3C2DB6"
  ),

  // ===== K line — klister =====
  // Colours follow the printed 60 g tubes, which are coloured by grade
  // (K50 Silver is teal, K80 Black is a copper tube).

  WaxProduct(
    brand: .rode, code: "K10", nameKey: "Wax_RodeK10_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .frozenCorn: [TempRangeC(-14, -6)]
    ],
    notesKey: "Wax_RodeK10_Notes",
    primaryColor: "#0C7CDE", secondaryColor: "#1C2C96"
  ),

  WaxProduct(
    brand: .rode, code: "K20", nameKey: "Wax_RodeK20_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .frozenCorn: [TempRangeC(-7, -3)],
      .transformedMoistFine: [TempRangeC(-7, -3)],
    ],
    primaryColor: "#3429B4", secondaryColor: "#5C93EA"
  ),

  WaxProduct(
    brand: .rode, code: "K30", nameKey: "Wax_RodeK30_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-3, 1)],
      .frozenCorn: [TempRangeC(-3, -1)],
      .wetCorn: [TempRangeC(-3, 1)],
    ],
    notesKey: "Wax_RodeK30_Notes",
    primaryColor: "#AF0A6F", secondaryColor: "#3F55CE"
  ),

  WaxProduct(
    brand: .rode, code: "K36", nameKey: "Wax_RodeK36_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .frozenCorn: [TempRangeC(-5, -1)],
      .transformedMoistFine: [TempRangeC(-5, -1)],
    ],
    primaryColor: "#F80A6E", secondaryColor: "#3450C6"
  ),

  WaxProduct(
    brand: .rode, code: "K40", nameKey: "Wax_RodeK40_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-2, 4)],
      .wetCorn: [TempRangeC(-2, 4)],
      .frozenCorn: [TempRangeC(-2, 0)],
    ],
    notesKey: "Wax_RodeK40_Notes",
    primaryColor: "#EE0C28", secondaryColor: "#2F6FD6"
  ),

  WaxProduct(
    brand: .rode, code: "K46", nameKey: "Wax_RodeK46_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(0, 3)],
      .wetCorn: [TempRangeC(0, 3)],
    ],
    primaryColor: "#B00A34", secondaryColor: "#345ACB"
  ),

  WaxProduct(
    brand: .rode, code: "K50", nameKey: "Wax_RodeK50_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .wetCorn: [TempRangeC(1, 5)],
      .veryWetCorn: [TempRangeC(1, 5)],
    ],
    notesKey: "Wax_RodeK50_Notes",
    primaryColor: "#4B8A97", secondaryColor: "#2F72C4"
  ),

  WaxProduct(
    brand: .rode, code: "K52", nameKey: "Wax_RodeK52_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .wetCorn: [TempRangeC(0, 4)],
      .veryWetCorn: [TempRangeC(0, 4)],
    ],
    primaryColor: "#63BBE2", secondaryColor: "#2C7FCC"
  ),

  WaxProduct(
    brand: .rode, code: "K60", nameKey: "Wax_RodeK60_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .wetCorn: [TempRangeC(0, 2)],
      .veryWetCorn: [TempRangeC(0, 2)],
    ],
    primaryColor: "#F1DA08", secondaryColor: "#2A2E9C"
  ),

  WaxProduct(
    brand: .rode, code: "K70", nameKey: "Wax_RodeK70_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(0, 0)],
      .frozenCorn: [TempRangeC(0, 0)],
      .wetCorn: [TempRangeC(0, 0)],
    ],
    notesKey: "Wax_RodeK70_Notes",
    primaryColor: "#F88C26", secondaryColor: "#2A44BC"
  ),

  WaxProduct(
    brand: .rode, code: "K76", nameKey: "Wax_RodeK76_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-6, 6)],
      .frozenCorn: [TempRangeC(-6, 0)],
      .wetCorn: [TempRangeC(-6, 6)],
      .veryWetCorn: [TempRangeC(0, 6)],
    ],
    notesKey: "Wax_RodeK76_Notes",
    primaryColor: "#6FC0EC", secondaryColor: "#FFFFFF"
  ),

  WaxProduct(
    brand: .rode, code: "K80", nameKey: "Wax_RodeK80_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-2, 5)],
      .wetCorn: [TempRangeC(-2, 5)],
      .veryWetCorn: [TempRangeC(0, 5)],
    ],
    primaryColor: "#CB8D68", secondaryColor: "#2F6FD6"
  ),

  WaxProduct(
    brand: .rode, code: "K90", nameKey: "Wax_RodeK90_Name", seriesCode: "K", kind: .binder,
    ranges: [
      .transformedMoistFine: [TempRangeC(-12, 10)],
      .frozenCorn: [TempRangeC(-12, 10)],
      .wetCorn: [TempRangeC(-12, 10)],
      .veryWetCorn: [TempRangeC(-12, 15)],
    ],
    notesKey: "Wax_RodeK90_Notes",
    primaryColor: "#4B474F", secondaryColor: "#F5CE2C"
  ),
]
