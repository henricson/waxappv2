//
//  WaxSnippets.swift
//  waxappv2
//
//  The cards Siri shows with its answers.
//

import AppIntents
import SwiftUI

private struct SnippetIcon: View {
  let product: WaxProduct
  let height: CGFloat

  var body: some View {
    WaxIcon(product: product)
      .frame(width: height * WaxIcon.aspect(for: product), height: height)
      .accessibilityHidden(true)
  }
}

/// Grip and glide side by side under the conditions they are for.
struct WaxAnswerSnippet: View {
  let briefing: WaxBriefing

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 1) {
          Text(verbatim: briefing.place).fontWeight(.semibold)
          Label(briefing.hour.conditions.snowType.title, systemImage: briefing.hour.conditions.snowType.iconName)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Text(verbatim: briefing.temperature).font(.title3.weight(.semibold))
      }
      .font(.subheadline)
      .lineLimit(1)

      HStack(alignment: .bottom, spacing: 20) {
        pick(.grip, briefing.grip)
        pick(.glide, briefing.glide)
      }

      if let verdict = briefing.verdict {
        Label(verdict.text, systemImage: "clock")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
    }
    .padding()
  }

  @ViewBuilder
  private func pick(_ domain: WaxDomain, _ pick: WaxPick) -> some View {
    if let product = pick.top?.product {
      HStack(alignment: .bottom, spacing: 10) {
        SnippetIcon(product: product, height: 78)
        VStack(alignment: .leading, spacing: 1) {
          Text(domain.title).font(.caption).foregroundStyle(.secondary)
          Text(verbatim: product.code).font(.title2.weight(.bold))
          Text(product.name).font(.caption).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
    }
  }
}

/// The steps to tick off right on the card, and a way into the full guide.
/// Siri writes the conditions and the wax above it.
struct PrepSnippet: View {
  let briefing: WaxBriefing
  let includesGlide: Bool
  let done: Set<String>

  var body: some View {
    let steps = briefing.plan.steps(includingGlide: includesGlide)

    VStack(alignment: .leading, spacing: 11) {
      ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
        row(index + 1, step)
      }

      Button(intent: OpenPrepGuideIntent()) {
        Text("Open in GetGrip").frame(maxWidth: .infinity)
      }
      .buttonStyle(.bordered)
      .padding(.top, 2)
    }
    .padding()
  }

  private func row(_ number: Int, _ step: PrepStep) -> some View {
    let isDone = done.contains(step.id)
    return Button(intent: TogglePrepStepIntent(step: step.id)) {
      HStack(alignment: .center, spacing: 12) {
        Image(systemName: isDone ? "checkmark.circle.fill" : "\(number).circle")
          .font(.title2)
          .foregroundStyle(isDone ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
        VStack(alignment: .leading, spacing: 1) {
          Text(verbatim: step.title)
            .font(.subheadline.weight(.semibold))
            .strikethrough(isDone)
          Text(verbatim: step.summary)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .opacity(isDone ? 0.6 : 1)
        Spacer(minLength: 0)
        if let product = step.product { SnippetIcon(product: product, height: 38) }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("Prep_Step_Done \(number) \(step.title)"))
    .accessibilityValue(Text(verbatim: step.summary))
    .accessibilityAddTraits(isDone ? [.isSelected] : [])
  }
}

struct ApplySnippet: View {
  let product: WaxProduct
  let steps: [String]

  var body: some View {
    HStack(alignment: .top, spacing: 16) {
      SnippetIcon(product: product, height: 96)
      VStack(alignment: .leading, spacing: 8) {
        Text(verbatim: "\(product.code) \(product.name)").font(.headline)
        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "\(index + 1)").foregroundStyle(.secondary).monospacedDigit()
            Text(verbatim: step).fixedSize(horizontal: false, vertical: true)
          }
          .font(.subheadline)
        }
      }
      Spacer(minLength: 0)
    }
    .padding()
  }
}
