//
//  HeaderCanView.swift
//  waxappv2
//
//  The hero: one large, well-lit container for the wax or glider of the day.
//

import SwiftUI

struct HeaderCanView: View {
  let recommendation: WaxRecommendation
  var showsConfidence: Bool = true
  /// The base to lay down first, shown as the step before this wax.
  var preparation: PreparationAdvice? = nil
  /// Shows a wax's details: the pick itself, or the base layer under it.
  /// Without it the hero is purely informational.
  var onShowDetail: ((WaxProduct) -> Void)? = nil

  @Environment(\.colorScheme) private var colorScheme

  private var product: WaxProduct { recommendation.product }

  /// The page behind the hero is a neutral grouped background with only a
  /// faint wash of the wax colour, so the caption uses the semantic text
  /// colours rather than contrasting against the product colour.
  private var onBackground: Color { .primary }

  var body: some View {
    VStack(spacing: 0) {
      artworkSlot
        .frame(maxWidth: .infinity, maxHeight: .infinity)

      caption
        .padding(.top, 12)
    }
  }

  // MARK: - Artwork

  /// Every container is drawn at its real proportions and stands on the
  /// bottom edge, so a tube, a tin and a glide pack share one baseline.
  @ViewBuilder
  private var artworkSlot: some View {
    if let onShowDetail {
      Button {
        onShowDetail(product)
      } label: {
        artwork
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .contentShape(.rect)
      }
      .buttonStyle(.tactileCard(scale: 0.96))
      .accessibilityHidden(true)
    } else {
      artwork
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
  }

  private var artwork: some View {
    WaxIcon(product: product)
      .shadow(color: .black.opacity(0.18), radius: 10, y: 6)
  }

  // MARK: - Caption

  private var caption: some View {
    VStack(spacing: 6) {
      VStack(spacing: 3) {
        Text(product.name)
          .font(.title2.weight(.bold))
          .multilineTextAlignment(.center)
          .foregroundStyle(onBackground)

        HStack(spacing: 6) {
          Text(product.code)
            .fontWeight(.medium)

          Text(verbatim: "•")

          Text(product.kindDisplay)

          if product.brand != .swix {
            Text(verbatim: "•")
            Text(product.brand.displayName)
          }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("\(product.name), \(product.code), \(product.kindDisplay)"))

      if showsConfidence || onShowDetail != nil {
        HStack(spacing: 12) {
          if showsConfidence {
            confidenceBadge
          }
          if onShowDetail != nil {
            detailButton
          }
        }
        .padding(.top, 3)
      }

      // The slot is always there, so the artwork above keeps its size
      // whether or not a base layer is advised.
      ZStack {
        if let preparation {
          preparationRow(preparation)
            .transition(.opacity)
        }
      }
      .frame(height: preparation == nil ? 0 : 52)
      .padding(.top, preparation == nil ? 0 : 8)
      .animation(.smooth(duration: 0.25), value: preparation)
    }
    .padding(.horizontal, 20)
  }

  /// Non-interactive match quality indicator. Intentionally flat typography
  /// with a semantic symbol — never glass or a pill button — so it never
  /// competes with or mimics interactive controls.
  @ViewBuilder
  private var confidenceBadge: some View {
    let isConfident = recommendation.score >= WaxRecommender.confidentThreshold

    HStack(spacing: 5) {
      Image(systemName: isConfident ? "checkmark.seal.fill" : "questionmark.circle.fill")
        .font(.caption.weight(.semibold))
        .foregroundStyle(isConfident ? Color.green : Color.orange)

      Text(isConfident ? "Strong match" : "Closest match")
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
    }
    .accessibilityElement(children: .combine)
  }

  /// Interactive entry into the detail sheet: accent-tinted interactive Liquid
  /// Glass capsule with a chevron so it unmistakably reads as a button next to
  /// the flat match status.
  private var detailButton: some View {
    Button {
      onShowDetail?(product)
    } label: {
      HStack(spacing: 4) {
        Image(systemName: "info.circle")
          .font(.caption.weight(.semibold))
        Text("About this wax")
          .font(.caption.weight(.semibold))
        Image(systemName: "chevron.right")
          .font(.system(size: 9, weight: .bold))
          .opacity(0.7)
      }
      .foregroundStyle(.tint)
      .padding(.horizontal, 11)
      .padding(.vertical, 6)
      .contentShape(.capsule)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .capsule)
    .accessibilityIdentifier("heroDetailButton")
  }

  @ViewBuilder
  private func preparationRow(_ advice: PreparationAdvice) -> some View {
    if let base = advice.product, let onShowDetail {
      Button {
        onShowDetail(base)
      } label: {
        PreparationStep(advice: advice, isInteractive: true)
      }
      .buttonStyle(.tactileCard)
      .accessibilityHint("Shows details about this wax")
    } else {
      PreparationStep(advice: advice, isInteractive: false)
    }
  }
}

// MARK: - Preparation step

/// The layer that goes on before the recommended wax: the user's own base
/// product with its container, or the kind of base to get.
private struct PreparationStep: View {
  let advice: PreparationAdvice
  let isInteractive: Bool

  var body: some View {
    HStack(spacing: 10) {
      if let product = advice.product {
        WaxIcon(product: product)
          .frame(width: 18, height: 28)
      } else {
        Image(systemName: "square.stack.3d.down.forward")
          .font(.callout)
          .foregroundStyle(.secondary)
          .frame(width: 18)
      }

      VStack(alignment: .leading, spacing: 1) {
        Text(advice.title)
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.primary)
        Text(advice.detail)
          .font(.caption2)
          .foregroundStyle(.secondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }

      if isInteractive {
        Spacer(minLength: 4)
        Image(systemName: "chevron.right")
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.tertiary)
      }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
    .frame(maxWidth: 360, alignment: .leading)
    .background {
      if isInteractive {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(Color(.secondarySystemGroupedBackground))
          .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
              .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
          )
          .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
      } else {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(.quaternary.opacity(0.6))
      }
    }
    .contentShape(.rect(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .combine)
  }
}

// MARK: - Previews

#Preview("Hard wax") {
  let product = WaxCatalog.all.first { $0.kind == .hardwax }!
  HeaderCanView(
    recommendation: WaxRecommendation(
      product: product, score: 0.92,
      matchedRange: TempRangeC(-15, -8), factors: []
    ),
    onShowDetail: { _ in }
  )
  .frame(height: 290)
  .padding()
  .background(Color(.systemGroupedBackground))
}

#Preview("Klister") {
  let product = WaxCatalog.all.first { $0.kind == .klister }!
  let base = WaxCatalog.all.first { $0.kind == .binder }
  HeaderCanView(
    recommendation: WaxRecommendation(
      product: product, score: 0.48,
      matchedRange: TempRangeC(-5, 3), factors: []
    ),
    preparation: PreparationAdvice(product: base, reason: .klisterBase),
    onShowDetail: { _ in }
  )
  .frame(height: 330)
  .padding()
  .background(Color(.systemGroupedBackground))
}

#Preview("Glider") {
  let product = WaxCatalog.all.first { $0.kind == .glideHot }!
  HeaderCanView(
    recommendation: WaxRecommendation(
      product: product, score: 0.88,
      matchedRange: TempRangeC(-12, -6), factors: []
    ),
    onShowDetail: { _ in }
  )
  .frame(height: 290)
  .padding()
  .background(Color(.systemGroupedBackground))
}
