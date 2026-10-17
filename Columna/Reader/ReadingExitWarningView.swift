//
//  ReadingExitWarningView.swift
//  Columna
//
//  Full-screen check before leaving a sitting that has already been open
//  for a few seconds. Continue returns to the page; Exit closes it.
//

import SwiftUI

struct ReadingExitWarningView: View {
    let readingTitle: String?
    let dayNumber: Int?
    let onContinue: () -> Void
    let onExit: () -> Void

    /// Close asks first once a sitting has been open at least this long.
    static let minimumOpenInterval: TimeInterval = 5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private static let exitRed = Color(red: 0.72, green: 0.28, blue: 0.24)

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            heroBadge
                .frame(height: 220)

            VStack(spacing: 10) {
                Text("Exit early?")
                    .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                    .foregroundStyle(ColumnaPalette.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                Text("Do you want to leave this reading before you finish?")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)

                if let readingTitle, !readingTitle.isEmpty {
                    Text(dayNumber.map { "Day \($0)  ·  \(readingTitle)" } ?? readingTitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(ColumnaPalette.bronze.opacity(0.16), in: Capsule(style: .continuous))
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 28)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 18)

            Spacer(minLength: 20)

            VStack(spacing: 12) {
                Button("Continue") {
                    ColumnaSound.tap.play()
                    onContinue()
                }
                .buttonStyle(ColumnaPrimaryButtonStyle())
                .accessibilityHint("Returns to this reading.")

                Button("Exit") {
                    ColumnaSound.tap.play()
                    onExit()
                }
                .buttonStyle(.plain)
                .font(.headline)
                .foregroundStyle(Self.exitRed)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .contentShape(Rectangle())
                .accessibilityHint("Closes this reading without finishing it.")
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 24)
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
        .sensoryFeedback(.warning, trigger: appeared)
        .accessibilityAddTraits(.isModal)
    }

    private var heroBadge: some View {
        ZStack {
            Circle()
                .fill(Self.exitRed.opacity(0.16))
                .frame(width: 168, height: 168)
                .scaleEffect(appeared ? 1 : 0.55)

            Circle()
                .fill(ColumnaPalette.parchment)
                .frame(width: 118, height: 118)
                .overlay {
                    Circle()
                        .stroke(Self.exitRed, lineWidth: 6)
                }
                .shadow(color: Self.exitRed.opacity(0.22), radius: 16, y: 8)
                .scaleEffect(appeared ? 1 : 0.2)

            Image(systemName: "door.left.hand.open")
                .font(.system(size: 48, weight: .bold))
                .foregroundStyle(Self.exitRed)
                .scaleEffect(appeared ? 1 : 0.2)
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    ReadingExitWarningView(
        readingTitle: "The desire for God",
        dayNumber: 1,
        onContinue: {},
        onExit: {}
    )
}
