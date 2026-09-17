//
//  StreakGraceSheet.swift
//  Columna
//
//  Shown after a single missed day. Today still saves the streak.
//

import SwiftUI

struct StreakGraceSheet: View {
    let streak: Int
    let onStartToday: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            Image(systemName: "flame.fill")
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(ColumnaPalette.bronze)
                .symbolRenderingMode(.hierarchical)
                .padding(.bottom, 18)
                .accessibilityHidden(true)

            Text("Never miss twice")
                .font(.title.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(explanation)
                .font(.body)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
                .padding(.top, 10)

            Spacer(minLength: 16)

            Button("Start today's reading", action: onStartToday)
                .buttonStyle(ColumnaPrimaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .accessibilityHint("Opens today's Catechism sitting.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .tint(ColumnaPalette.bronze)
    }

    private var explanation: String {
        let unit = streak == 1 ? "day" : "days"
        return "You missed yesterday, but your \(streak)-\(unit) streak is still here. Finish today's sitting and it continues. Miss a second day and it goes out."
    }
}

#Preview {
    StreakGraceSheet(streak: 4, onStartToday: {})
}
