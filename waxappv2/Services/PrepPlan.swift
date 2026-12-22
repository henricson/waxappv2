//
//  PrepPlan.swift
//  waxappv2
//
//  The job in the order it is done. Most days that is grip alone; the glide
//  wax lasts for many outings. When glide is redone too it goes first,
//  because it is ironed and scraped, which would ruin a finished grip zone.
//
//  The guide on screen and Siri's answer are both read from this.
//

import Foundation

struct PrepStep: Identifiable, Equatable {
  enum Kind: String { case clean, glideBase, glide, gripBase, grip, finish }

  let kind: Kind
  let title: String
  /// One line on where it goes or why.
  let summary: String
  let product: WaxProduct?
  let instructions: [String]

  var id: String { kind.rawValue }

  /// Steps that are only for a ski whose glide is redone.
  var isGlide: Bool { kind == .glide || kind == .glideBase }
}

struct PrepPlan: Equatable, Identifiable {
  let id = UUID()
  /// Everything, glide included.
  let allSteps: [PrepStep]
  let glide: WaxProduct?
  let grip: WaxProduct?

  /// The steps to do, with or without the glide wax.
  func steps(includingGlide: Bool) -> [PrepStep] {
    includingGlide ? allSteps : allSteps.filter { !$0.isGlide }
  }

  init(
    conditions: WaxConditions, glideProducts: [WaxProduct], gripProducts: [WaxProduct],
    outlook: WaxOutlook?
  ) {
    let glidePick = WaxRecommender.pick(products: glideProducts, conditions: conditions)
    let gripPick = WaxRecommender.pick(products: gripProducts, conditions: conditions)
    glide = glidePick.top?.product
    grip = gripPick.top?.product

    var steps = [
      PrepStep(
        kind: .clean, title: String(localized: "PrepStep_Clean_Title"),
        summary: String(localized: "PrepStep_Clean_Detail"), product: nil, instructions: [])
    ]

    func add(_ kind: PrepStep.Kind, _ product: WaxProduct, _ summary: String) {
      steps.append(
        PrepStep(
          kind: kind, title: "\(product.code) \(product.name)", summary: summary,
          product: product, instructions: ApplicationGuide.steps(for: product.kind)))
    }

    /// A base layer, named when it is known and by type when it is not.
    func addBase(_ kind: PrepStep.Kind, _ advice: PreparationAdvice?) {
      guard let advice else { return }
      if let product = advice.product {
        add(kind, product, advice.detail)
      } else {
        steps.append(
          PrepStep(kind: kind, title: advice.title, summary: advice.detail, product: nil, instructions: []))
      }
    }

    if let glide {
      addBase(.glideBase, glidePick.preparation)
      add(.glide, glide, String(localized: "PrepStep_Glide_Where"))
    }
    if let grip {
      addBase(.gripBase, gripPick.preparation)
      add(.grip, grip, String(localized: "PrepStep_Grip_Where"))
    }

    // The last word: whether to take another wax along.
    let finish: String
    if case .changes(let next, let date)? = outlook?.verdict(products: gripProducts) {
      finish = String(localized: "PrepStep_Finish_Bring \(next.code) \(OutlookVerdict.spokenHour(date))")
    } else {
      finish = String(localized: "PrepStep_Finish_Detail")
    }
    steps.append(
      PrepStep(
        kind: .finish, title: String(localized: "PrepStep_Finish_Title"), summary: finish,
        product: nil, instructions: []))
    allSteps = steps
  }
}
