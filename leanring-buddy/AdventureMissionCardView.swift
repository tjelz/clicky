//
//  AdventureMissionCardView.swift
//  leanring-buddy
//
//  Compact mission card shown on the cursor overlay during Adventure Mode.
//

import SwiftUI

struct AdventureMissionCardView: View {
    let adventureMission: AdventureMission
    let currentStepIndex: Int

    private var totalStepCount: Int {
        adventureMission.steps.count
    }

    private var displayedStepNumber: Int {
        min(currentStepIndex + 1, totalStepCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(adventureMission.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)

            Text(adventureMission.objective)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white.opacity(0.85))

            if totalStepCount > 0 {
                Text("Step \(displayedStepNumber) of \(totalStepCount)")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Color.white.opacity(0.2))
                            .frame(height: 3)

                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Color.white.opacity(0.9))
                            .frame(
                                width: geometry.size.width * progressFraction,
                                height: 3
                            )
                    }
                }
                .frame(height: 3)
            }

            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(adventureMission.steps.enumerated()), id: \.offset) { stepIndex, stepText in
                    HStack(alignment: .top, spacing: 4) {
                        Text(stepIndex == currentStepIndex ? "▸" : "·")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(stepIndex == currentStepIndex ? .white : .white.opacity(0.5))

                        Text(stepText)
                            .font(.system(size: 9, weight: stepIndex == currentStepIndex ? .semibold : .regular))
                            .foregroundColor(stepIndex == currentStepIndex ? .white : .white.opacity(0.65))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: 260, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black.opacity(0.75))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(DS.Colors.overlayCursorBlue.opacity(0.6), lineWidth: 1)
                )
                .shadow(color: DS.Colors.overlayCursorBlue.opacity(0.35), radius: 8, x: 0, y: 2)
        )
    }

    private var progressFraction: CGFloat {
        guard totalStepCount > 0 else { return 0 }
        return CGFloat(displayedStepNumber) / CGFloat(totalStepCount)
    }
}
