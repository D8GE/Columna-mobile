//
//  SectionCompleteView.swift
//  Columna
//
//  Full-screen celebration after finishing a CCC part. Awards a flat XP bonus
//  and names the part that comes next on the Journey path.
//

import SwiftUI

struct SectionCompleteView: View {
    let completion: JourneySectionCompletion
    let earnedXP: Int
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            ZStack {
                CelebrationBurst(isActive: appeared && !reduceMotion)
                    .frame(height: 220)
                    .allowsHitTesting(false)

                heroBadge
            }
            .frame(height: 220)

            VStack(spacing: 10) {
                Text("Section complete")
                    .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                    .foregroundStyle(ColumnaPalette.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                Text("You finished \(completion.finishedPartName).")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                if let next = completion.nextPartName {
                    VStack(spacing: 6) {
                        Text("Up next")
                            .font(.caption.weight(.bold))
                            .tracking(1.2)
                            .foregroundStyle(ColumnaPalette.bronzeDeep)
                        Text(next)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(ColumnaPalette.bronzeDeep)
                            .multilineTextAlignment(.center)
                        if let detail = completion.nextSectionTitle, !detail.isEmpty {
                            Text(detail)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(ColumnaPalette.inkMuted)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
                    .background(ColumnaPalette.bronze.opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.top, 10)
                    .padding(.horizontal, 28)
                } else {
                    Text("You’ve walked the whole Catechism.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)
                        .multilineTextAlignment(.center)
                        .padding(.top, 10)
                        .padding(.horizontal, 28)
                }
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 18)

            CompleteStatChip(symbol: "star.fill", label: "XP", value: "+\(earnedXP)")
                .padding(.top, 28)
                .padding(.horizontal, 72)
                .opacity(appeared ? 1 : 0)

            Spacer(minLength: 20)

            Button("Continue") {
                ColumnaSound.tap.play()
                onContinue()
            }
            .buttonStyle(ColumnaPrimaryButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 24)
            .accessibilityHint("Closes this celebration.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.58, dampingFraction: 0.74)) {
                    appeared = true
                }
            }
        }
        .sensoryFeedback(.success, trigger: appeared)
        .accessibilityAddTraits(.isModal)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibility)
    }

    private var heroBadge: some View {
        ZStack {
            Circle()
                .fill(ColumnaPalette.completed.opacity(0.18))
                .frame(width: 168, height: 168)
                .scaleEffect(appeared ? 1 : 0.55)

            Circle()
                .fill(ColumnaPalette.completed)
                .frame(width: 118, height: 118)
                .shadow(color: ColumnaPalette.completed.opacity(0.35), radius: 16, y: 8)
                .scaleEffect(appeared ? 1 : 0.2)

            Image(systemName: "flag.checkered")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(ColumnaPalette.onBronze)
                .symbolEffect(.bounce, value: appeared)
                .scaleEffect(appeared ? 1 : 0.2)
        }
        .accessibilityHidden(true)
    }

    private var accessibility: String {
        var parts = ["Section complete", "You finished \(completion.finishedPartName)", "+\(earnedXP) XP"]
        if let next = completion.nextPartName {
            parts.append("Up next, \(next)")
            if let detail = completion.nextSectionTitle {
                parts.append(detail)
            }
        } else {
            parts.append("You’ve walked the whole Catechism")
        }
        return parts.joined(separator: ". ")
    }
}

#Preview {
    SectionCompleteView(
        completion: JourneySectionCompletion(
            finishedPartName: "Prologue",
            nextPartName: "Christian Prayer",
            nextSectionTitle: "Section One Prayer in the Christian Life"
        ),
        earnedXP: 100,
        onContinue: {}
    )
}
