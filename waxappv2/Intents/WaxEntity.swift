//
//  WaxEntity.swift
//  waxappv2
//
//  A wax as Siri, Spotlight and Shortcuts know it.
//

import AppIntents
import CoreSpotlight
import SwiftUI

struct WaxEntity: AppEntity, IndexedEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Wax"
  static let defaultQuery = WaxEntityQuery()

  /// The catalogue's own id ("swix.V45"), which never changes.
  let id: String

  @Property(title: "Name")
  var name: String

  @Property(title: "Kind")
  var kind: String

  init(_ product: WaxProduct) {
    id = product.id
    colorName = product.name
    name = "\(product.brand.displayName) \(product.code)"
    kind = product.kindDisplay
  }

  /// "Violet Special": the other thing people call it.
  let colorName: String

  var product: WaxProduct? { WaxCatalog.product(withID: id) }

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(title: "\(name)", subtitle: "\(colorName)")
  }

  var attributeSet: CSSearchableItemAttributeSet {
    let attributes = defaultAttributeSet
    attributes.contentDescription = [colorName, kind].joined(separator: " · ")
    attributes.keywords = [product?.code, colorName, kind, product?.brand.displayName].compactMap { $0 }
    return attributes
  }
}

struct WaxEntityQuery: EntityStringQuery {
  func entities(for identifiers: [WaxEntity.ID]) async throws -> [WaxEntity] {
    identifiers.compactMap(WaxCatalog.product(withID:)).map(WaxEntity.init)
  }

  /// Matches "V45", "v 45", "Swix V45" and "violet special".
  func entities(matching string: String) async throws -> [WaxEntity] {
    func plain(_ text: String) -> String {
      text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        .filter { $0.isLetter || $0.isNumber }
    }
    let query = plain(string)
    guard !query.isEmpty else { return [] }
    let owned = Set(Self.library.map(\.id))

    return WaxCatalog.all
      .compactMap { product -> (WaxProduct, Int)? in
        let code = plain(product.code)
        let names = [code, plain(product.brand.displayName) + code, plain(product.name)]
        if names.contains(query) { return (product, 0) }
        if names.contains(where: { $0.hasPrefix(query) }) { return (product, 1) }
        if names.contains(where: { $0.contains(query) }) { return (product, 2) }
        return nil
      }
      // The closest match first, and what the skier owns before the rest.
      .sorted { ($0.1, owned.contains($0.0.id) ? 0 : 1) < ($1.1, owned.contains($1.0.id) ? 0 : 1) }
      .map { WaxEntity($0.0) }
  }

  func suggestedEntities() async throws -> [WaxEntity] {
    Self.library.map(WaxEntity.init)
  }

  /// The waxes ticked in the app.
  private static var library: [WaxProduct] {
    let shared = SharedAppState.load() ?? .initial
    return shared.visibleProducts(in: .grip) + shared.visibleProducts(in: .glide)
  }
}

// MARK: - Spotlight

enum WaxSpotlight {
  private static let indexedKey = "spotlight.indexedVersion"

  /// Puts the catalogue in Spotlight, once per version and language.
  static func indexIfNeeded() async {
    let version = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
    let release = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    let stamp = [release, version, Bundle.main.preferredLocalizations.first ?? ""].joined(separator: "-")
    guard UserDefaults.standard.string(forKey: indexedKey) != stamp else { return }
    do {
      try await CSSearchableIndex.default().indexAppEntities(WaxCatalog.all.map(WaxEntity.init))
      UserDefaults.standard.set(stamp, forKey: indexedKey)
    } catch {
      // Spotlight is a convenience; the next launch tries again.
    }
  }
}
