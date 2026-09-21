//
//  ColumnaButtonStyles.swift
//  Columna
//
//  Physical-feeling pills: a face sitting on a darker lip. Pressing sinks the
//  face into the lip instead of dimming it.
//

import SwiftUI

struct ColumnaPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    private let lipDepth: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(ColumnaPalette.onBronze)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Capsule(style: .continuous).fill(ColumnaPalette.bronzeDeep))
            .offset(y: configuration.isPressed ? lipDepth : 0)
            .padding(.bottom, lipDepth)
            .background(Capsule(style: .continuous).fill(ColumnaPalette.bronzeEdge))
            .contentShape(Capsule(style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct ColumnaSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    private let lipDepth: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(ColumnaPalette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Capsule(style: .continuous).fill(ColumnaPalette.parchmentDeep))
            .overlay(Capsule(style: .continuous).stroke(ColumnaPalette.stone, lineWidth: 1.5))
            .offset(y: configuration.isPressed ? lipDepth : 0)
            .padding(.bottom, lipDepth)
            .background(Capsule(style: .continuous).fill(ColumnaPalette.stone))
            .contentShape(Capsule(style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct ColumnaDestructiveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    private let lipDepth: CGFloat = 4
    private let face = Color(red: 0.72, green: 0.28, blue: 0.24)
    private let lip = Color(red: 0.52, green: 0.16, blue: 0.14)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(ColumnaPalette.onBronze)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Capsule(style: .continuous).fill(face))
            .offset(y: configuration.isPressed ? lipDepth : 0)
            .padding(.bottom, lipDepth)
            .background(Capsule(style: .continuous).fill(lip))
            .contentShape(Capsule(style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// Face of a capsule sits on a darker lip. Pressing slides the face down into it.
struct SectionPillButtonStyle: ButtonStyle {
    var lip: Color = ColumnaPalette.bronzeEdge
    var lipDepth: CGFloat = 3.5
    var playsPressHaptic = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? lipDepth : 0)
            .padding(.bottom, lipDepth)
            .background {
                Capsule(style: .continuous)
                    .fill(lip)
            }
            .contentShape(Capsule())
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
            .sensoryFeedback(trigger: configuration.isPressed) { _, pressed in
                playsPressHaptic && pressed ? .selection : nil
            }
    }
}

#Preview {
    VStack(spacing: 20) {
        Button("Begin the journey") {}
            .buttonStyle(ColumnaPrimaryButtonStyle())
        HStack(spacing: 12) {
            Button("Skip") {}
                .buttonStyle(ColumnaSecondaryButtonStyle())
            Button("Complete") {}
                .buttonStyle(ColumnaPrimaryButtonStyle())
        }
        Button("Disabled") {}
            .buttonStyle(ColumnaPrimaryButtonStyle())
            .disabled(true)
        Button("Restart journey") {}
            .buttonStyle(ColumnaDestructiveButtonStyle())
    }
    .padding(28)
    .background(ColumnaPalette.parchment)
}
