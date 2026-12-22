//
//  SwixGripData.swift
//  waxappv2
//
//  Swix kick (grip) wax catalogue.
//
//  Ranges follow Swix's own product pages and wax manual. Where Swix publishes
//  separate figures for new/falling snow and old/transformed snow, the colder
//  and wider old-snow band is applied to the transformed snow classes — a
//  given wax covers a colder band once the snow has rounded off.
//
//  Sources:
//  - https://swixsport.com/us/category/ski-wax/kick-wax (per-product ranges)
//  - https://swixsport.com/eu/article/wax-manual/factors-influencing-ski-waxing
//  - https://swixsport.com/eu/article/wax/fluorine-free-ski-waxing-swix (KN line)
//

import Foundation

// MARK: - Series

nonisolated let swixGripSeries: [WaxSeries] = [
  WaxSeries(
    brand: .swix, code: "V", domain: .grip,
    nameKey: "Series_Swix_V_Name", blurbKey: "Series_Swix_V_Blurb",
    isDefaultOn: true, isAdvanced: false
  ),
  WaxSeries(
    brand: .swix, code: "VP", domain: .grip,
    nameKey: "Series_Swix_VP_Name", blurbKey: "Series_Swix_VP_Blurb",
    isDefaultOn: false, isAdvanced: true
  ),
  WaxSeries(
    brand: .swix, code: "K", domain: .grip,
    nameKey: "Series_Swix_K_Name", blurbKey: "Series_Swix_K_Blurb",
    isDefaultOn: true, isAdvanced: false
  ),
  WaxSeries(
    brand: .swix, code: "KX", domain: .grip,
    nameKey: "Series_Swix_KX_Name", blurbKey: "Series_Swix_KX_Blurb",
    isDefaultOn: true, isAdvanced: false
  ),
  WaxSeries(
    brand: .swix, code: "KN", domain: .grip,
    nameKey: "Series_Swix_KN_Name", blurbKey: "Series_Swix_KN_Blurb",
    isDefaultOn: false, isAdvanced: true
  ),
]

// MARK: - Products

nonisolated let swixGripWaxes: [WaxProduct] = [

  // ===== V line — classic hardwax, recreational & training =====

  WaxProduct(
    brand: .swix, code: "V05", nameKey: "Wax_V05_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-25, -12)],
      .fineGrained: [TempRangeC(-25, -15)],
      .oldGrained: [TempRangeC(-25, -15)],
    ],
    notesKey: "Wax_V05_Notes",
    primaryColor: "#9DA8B0", secondaryColor: "#21201F"
  ),

  WaxProduct(
    brand: .swix, code: "V20", nameKey: "Wax_V20_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-15, -8)],
      .fineGrained: [TempRangeC(-18, -10)],
      .oldGrained: [TempRangeC(-18, -10)],
    ],
    primaryColor: "#66B321", secondaryColor: "#D3E4B4"
  ),

  WaxProduct(
    brand: .swix, code: "V30", nameKey: "Wax_V30_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-10, -2)],
      .fineGrained: [TempRangeC(-15, -5)],
      .oldGrained: [TempRangeC(-15, -5)],
    ],
    primaryColor: "#0390F6", secondaryColor: "#0261C4"
  ),

  WaxProduct(
    brand: .swix, code: "V40", nameKey: "Wax_V40_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-7, -1)],
      .fineGrained: [TempRangeC(-10, -3)],
      .oldGrained: [TempRangeC(-10, -3)],
    ],
    primaryColor: "#2438E0", secondaryColor: "#8A24D8"
  ),

  WaxProduct(
    brand: .swix, code: "V45", nameKey: "Wax_V45_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(-3, 0)],
      .moistFineGrained: [TempRangeC(-6, -2)],
      .oldGrained: [TempRangeC(-6, -2)],
    ],
    primaryColor: "#D92A96", secondaryColor: "#4590F0"
  ),

  // Swix publishes V50 as "0 °C" only — a genuine single-point range.
  WaxProduct(
    brand: .swix, code: "V50", nameKey: "Wax_V50_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 0)],
      .fineGrained: [TempRangeC(-3, -1)],
      .moistFineGrained: [TempRangeC(-3, -1)],
    ],
    notesKey: "Wax_V50_Notes",
    primaryColor: "#7A2F91", secondaryColor: "#BFB4C2"
  ),

  WaxProduct(
    brand: .swix, code: "V55", nameKey: "Wax_V55_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 1)],
      .moistFineGrained: [TempRangeC(-2, 0)],
      .oldGrained: [TempRangeC(-2, 0)],
    ],
    primaryColor: "#E62420", secondaryColor: "#C13A9C"
  ),

  WaxProduct(
    brand: .swix, code: "V60", nameKey: "Wax_V60_Name", seriesCode: "V", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 3)],
      .moistFineGrained: [TempRangeC(-1, 1)],
      .transformedMoistFine: [TempRangeC(-1, 1)],
    ],
    notesKey: "Wax_V60_Notes",
    primaryColor: "#F0401B", secondaryColor: "#BDBAB8"
  ),

  // ===== VP line — Pro hardwax =====

  WaxProduct(
    brand: .swix, code: "VP30", nameKey: "Wax_VP30_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-16, -8)],
      .fineGrained: [TempRangeC(-16, -8)],
      .oldGrained: [TempRangeC(-20, -12)],
    ],
    notesKey: "Wax_VP30_Notes",
    primaryColor: "#35A7EE", secondaryColor: "#1A1A1A"
  ),

  WaxProduct(
    brand: .swix, code: "VP40", nameKey: "Wax_VP40_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-10, -4)],
      .fineGrained: [TempRangeC(-10, -4)],
      .oldGrained: [TempRangeC(-14, -5)],
    ],
    primaryColor: "#2B86E3", secondaryColor: "#1A1A1A"
  ),

  WaxProduct(
    brand: .swix, code: "VP45", nameKey: "Wax_VP45_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-5, -1)],
      .fineGrained: [TempRangeC(-5, -1)],
      .oldGrained: [TempRangeC(-8, -3)],
    ],
    primaryColor: "#7D68E8", secondaryColor: "#1A1A1A"
  ),

  WaxProduct(
    brand: .swix, code: "VP50", nameKey: "Wax_VP50_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .newFallen: [TempRangeC(-3, 0)],
      .fineGrained: [TempRangeC(-3, 0)],
      .oldGrained: [TempRangeC(-6, -1)],
    ],
    primaryColor: "#B07CEB", secondaryColor: "#1A1A1A"
  ),

  WaxProduct(
    brand: .swix, code: "VP55", nameKey: "Wax_VP55_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(-2, 1)],
      .moistFineGrained: [TempRangeC(0, 1)],
      .oldGrained: [TempRangeC(-5, 0)],
    ],
    primaryColor: "#9A4FD0", secondaryColor: "#1A1A1A"
  ),

  WaxProduct(
    brand: .swix, code: "VP60", nameKey: "Wax_VP60_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(-1, 2)],
      .moistFineGrained: [TempRangeC(-1, 2)],
      .oldGrained: [TempRangeC(-4, -1)],
    ],
    primaryColor: "#CB3BA6", secondaryColor: "#1A1A1A"
  ),

  WaxProduct(
    brand: .swix, code: "VP65", nameKey: "Wax_VP65_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 2)],
      .oldGrained: [TempRangeC(-4, 0)],
      .transformedMoistFine: [TempRangeC(0, 0)],
    ],
    notesKey: "Wax_VP65_Notes",
    primaryColor: "#EE2A2C", secondaryColor: "#1A1A1A"
  ),

  WaxProduct(
    brand: .swix, code: "VP70", nameKey: "Wax_VP70_Name", seriesCode: "VP", kind: .hardwax,
    ranges: [
      .moistNewFallen: [TempRangeC(0, 3)],
      .transformedMoistFine: [TempRangeC(-1, 2)],
    ],
    notesKey: "Wax_VP70_Notes",
    primaryColor: "#F7B731", secondaryColor: "#1A1A1A"
  ),

  // ===== Universal klister (K) =====

  WaxProduct(
    brand: .swix, code: "K21S", nameKey: "Wax_K21S_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-5, 3)],
      .wetCorn: [TempRangeC(-5, 3)],
    ],
    notesKey: "Wax_K21S_Notes",
    primaryColor: "#A9AFB5", secondaryColor: "#E42C22"
  ),

  WaxProduct(
    brand: .swix, code: "K22", nameKey: "Wax_K22_Name", seriesCode: "K", kind: .klister,
    ranges: [
      .frozenCorn: [TempRangeC(-3, 10)],
      .wetCorn: [TempRangeC(-3, 10)],
      .veryWetCorn: [TempRangeC(0, 10)],
    ],
    notesKey: "Wax_K22_Notes",
    primaryColor: "#C3C8CC", secondaryColor: "#E42C22"
  ),

  // ===== KX klister =====

  WaxProduct(
    brand: .swix, code: "KX20", nameKey: "Wax_KX20_Name", seriesCode: "KX", kind: .binder,
    // A binder is laid down under klister rather than chosen for the day, so it
    // carries the broad window in which klister work is plausible at all.
    ranges: [
      .transformedMoistFine: [TempRangeC(-12, 10)],
      .frozenCorn: [TempRangeC(-12, 10)],
      .wetCorn: [TempRangeC(-12, 10)],
      .veryWetCorn: [TempRangeC(-12, 15)],
    ],
    notesKey: "Wax_KX20_Notes",
    primaryColor: "#4FA832", secondaryColor: "#8BD46E"
  ),

  WaxProduct(
    brand: .swix, code: "KX30", nameKey: "Wax_KX30_Name", seriesCode: "KX", kind: .klister,
    ranges: [
      .frozenCorn: [TempRangeC(-12, 0)]
    ],
    notesKey: "Wax_KX30_Notes",
    primaryColor: "#078AFE", secondaryColor: "#2226C1"
  ),

  WaxProduct(
    brand: .swix, code: "KX35N", nameKey: "Wax_KX35N_Name", seriesCode: "KX", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-8, 0)],
      .frozenCorn: [TempRangeC(-8, -1)],
    ],
    notesKey: "Wax_KX35N_Notes",
    primaryColor: "#2C5AF6", secondaryColor: "#B02BE2"
  ),

  WaxProduct(
    brand: .swix, code: "KX40S", nameKey: "Wax_KX40S_Name", seriesCode: "KX", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-4, 2)],
      .wetCorn: [TempRangeC(-4, 2)],
    ],
    notesKey: "Wax_KX40S_Notes",
    primaryColor: "#ACB0B5", secondaryColor: "#6B2A7E"
  ),

  WaxProduct(
    brand: .swix, code: "KX45N", nameKey: "Wax_KX45N_Name", seriesCode: "KX", kind: .klister,
    ranges: [
      .frozenCorn: [TempRangeC(-2, 4)],
      .wetCorn: [TempRangeC(-2, 4)],
    ],
    notesKey: "Wax_KX45N_Notes",
    primaryColor: "#BC6DEA", secondaryColor: "#0EB3D6"
  ),

  WaxProduct(
    brand: .swix, code: "KX55", nameKey: "Wax_KX55_Name", seriesCode: "KX", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-6, 4)],
      .wetCorn: [TempRangeC(-6, 4)],
    ],
    notesKey: "Wax_KX55_Notes",
    primaryColor: "#FD0778", secondaryColor: "#FF7A1F"
  ),

  WaxProduct(
    brand: .swix, code: "KX65", nameKey: "Wax_KX65_Name", seriesCode: "KX", kind: .klister,
    ranges: [
      .wetCorn: [TempRangeC(1, 5)],
      .veryWetCorn: [TempRangeC(1, 5)],
    ],
    notesKey: "Wax_KX65_Notes",
    primaryColor: "#E42F20", secondaryColor: "#F58A80"
  ),

  WaxProduct(
    brand: .swix, code: "KX75", nameKey: "Wax_KX75_Name", seriesCode: "KX", kind: .klister,
    ranges: [
      .veryWetCorn: [TempRangeC(2, 15)]
    ],
    notesKey: "Wax_KX75_Notes",
    primaryColor: "#E02C1A", secondaryColor: "#F3BE12"
  ),

  // ===== KN — Nero, fluor-free pro klister =====

  WaxProduct(
    brand: .swix, code: "KN33", nameKey: "Wax_KN33_Name", seriesCode: "KN", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-7, 1)],
      .frozenCorn: [TempRangeC(-7, -1)],
      .wetCorn: [TempRangeC(-7, 1)],
    ],
    notesKey: "Wax_KN33_Notes",
    primaryColor: "#C56BDB", secondaryColor: "#4FC4EC"
  ),

  WaxProduct(
    brand: .swix, code: "KN44", nameKey: "Wax_KN44_Name", seriesCode: "KN", kind: .klister,
    ranges: [
      .transformedMoistFine: [TempRangeC(-3, 4)],
      .wetCorn: [TempRangeC(-3, 4)],
      .veryWetCorn: [TempRangeC(0, 4)],
    ],
    notesKey: "Wax_KN44_Notes",
    primaryColor: "#E3262B", secondaryColor: "#2F6CEB"
  ),
]
