//
//  PrepGuideView.swift
//  waxappv2
//
//  The wax-room companion: every step for today's skis in the order it is
//  done, big enough to follow from the bench, ticked off with one tap. The
//  step you are on is open; the rest wait as single lines.
//

import AppIntents
import SwiftUI

struct PrepGuideView: View {
  /// Fixed when the sheet opens: weather arriving halfway through must not
  /// change the wax in your hand.
  let plan: PrepPlan

  /// Grip alone is the everyday job, so that is what the guide opens on.
  @State private var includesGlide: Bool

  init(plan: PrepPlan, includesGlide: Bool = false) {
    self.plan = plan
    _includesGlide = State(initialValue: plan.glide != nil && (includesGlide || plan.grip == nil))
  }

  @Environment(\.dismiss) private var dismiss
  @State private var done: Set<String> = []
  @State private var opened: String?

  private var steps: [PrepStep] { plan.steps(includingGlide: includesGlide) }
  private var current: PrepStep? { steps.first { !done.contains($0.id) } }
  private var isFinished: Bool { current == nil }
  private var doneCount: Int { steps.count { done.contains($0.id) } }

  var body: some View {
    NavigationStack {
      ScrollViewReader { scroller in
        ScrollView {
          VStack(alignment: .leading, spacing: 10) {
            if plan.grip != nil, plan.glide != nil {
              scopePicker
            }

            ProgressView(value: Double(doneCount), total: Double(steps.count))
              .padding(.vertical, 6)
              .accessibilityHidden(true)

            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
              PrepStepCard(
                number: index + 1, step: step,
                isDone: done.contains(step.id),
                isCurrent: current?.id == step.id,
                isOpen: (opened ?? current?.id) == step.id,
                onToggle: { toggle(step, scroller) },
                onOpen: { withAnimation(.smooth(duration: 0.3)) { opened = step.id } })
                .id(step.id)
            }

            if isFinished {
              Label("Prep_AllDone", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(.green)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
                .transition(.scale(0.9).combined(with: .opacity))
            } else if SiriAvailability.speaksAppLanguage {
              SiriTipView(intent: PrepareSkisIntent())
                .padding(.top, 8)
            }
          }
          .padding()
          .frame(maxWidth: 640)
          .frame(maxWidth: .infinity)
        }
      }
      .background(Color(.systemGroupedBackground))
      .navigationTitle("How to prep your skis")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
            .accessibilityIdentifier("prepGuideClose")
        }
      }
    }
    .sensoryFeedback(.success, trigger: isFinished) { _, finished in finished }
    .sensoryFeedback(.impact(weight: .light), trigger: done.count)
    // Waxy hands: the screen stays on for as long as the guide is up.
    .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
    .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
  }

  /// Which job it is today, and in a line when to choose which.
  private var scopePicker: some View {
    VStack(alignment: .leading, spacing: 10) {
      Picker("Prep_Scope", selection: $includesGlide.animation(.smooth(duration: 0.35))) {
        Text("Prep_Scope_Grip").tag(false)
        Text("Prep_Scope_Both").tag(true)
      }
      .pickerStyle(.segmented)
      .controlSize(.large)
      .accessibilityIdentifier("prepScope")

      Text(includesGlide ? "Prep_Scope_Both_Hint" : "Prep_Scope_Grip_Hint")
        .font(.footnote)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.opacity)
    }
  }

  private func toggle(_ step: PrepStep, _ scroller: ScrollViewProxy) {
    withAnimation(.smooth(duration: 0.35)) {
      if done.remove(step.id) == nil { done.insert(step.id) }
      opened = nil
      if let current { scroller.scrollTo(current.id, anchor: .center) }
    }
  }
}

private struct PrepStepCard: View {
  let number: Int
  let step: PrepStep
  let isDone: Bool
  let isCurrent: Bool
  let isOpen: Bool
  let onToggle: () -> Void
  let onOpen: () -> Void

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      Button(action: onToggle) {
        ZStack {
          if isCurrent {
            Circle().fill(.tint)
          } else {
            Circle().strokeBorder(.tertiary, lineWidth: 1.5)
              .opacity(isDone ? 0 : 1)
          }
          if isDone {
            Image(systemName: "checkmark.circle.fill")
              .resizable()
              .foregroundStyle(.white, .green)
          } else {
            Text(verbatim: "\(number)")
              .font(.subheadline.weight(.semibold))
              .monospacedDigit()
              .foregroundStyle(isCurrent ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
          }
        }
        .frame(width: 30, height: 30)
        .frame(width: 44, height: 44)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text("Prep_Step_Done \(number) \(step.title)"))
      .accessibilityAddTraits(isDone ? [.isSelected] : [])
      .accessibilityIdentifier("prepStep_\(step.id)")

      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: step.title)
            .font(.headline)
            .strikethrough(isDone, color: .secondary)
            .foregroundStyle(isDone ? .secondary : .primary)
          Text(verbatim: step.summary)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(isOpen ? nil : 2)
        }
        .frame(minHeight: 44, alignment: .center)

        if isOpen, !step.instructions.isEmpty {
          VStack(alignment: .leading, spacing: 9) {
            ForEach(step.instructions, id: \.self) { line in
              HStack(alignment: .firstTextBaseline, spacing: 9) {
                Circle().fill(.tertiary).frame(width: 5, height: 5)
                  .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
                Text(verbatim: line)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
          }
          .font(.body)
          .padding(.bottom, 4)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(.rect)
      .onTapGesture(perform: onOpen)

      if let product = step.product {
        let height: CGFloat = isOpen ? 88 : 44
        WaxIcon(product: product)
          .frame(width: height * WaxIcon.aspect(for: product), height: height)
          .opacity(isDone ? 0.5 : 1)
          .accessibilityHidden(true)
      }
    }
    .padding(.vertical, 10)
    .padding(.leading, 6)
    .padding(.trailing, 14)
    .background(
      Color(.secondarySystemGroupedBackground),
      in: RoundedRectangle(cornerRadius: 18, style: .continuous))
  }
}
