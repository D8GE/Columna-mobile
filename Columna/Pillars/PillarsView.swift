//
//  PillarsView.swift
//  Columna
//
//  Lookup by the four CCC parts. Separate from the Journey path: finishing a
//  sitting still awards XP and can extend the streak, without skipping unread
//  days on the path.
//

import SwiftData
import SwiftUI

struct PillarsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var focusedPart: CatechismPart = .professionOfFaith
    @State private var selectedPart: CatechismPart?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text("Look up a passage by pillar. Your Journey stays where you left it.")
                    .font(.subheadline)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                TabView(selection: $focusedPart) {
                    ForEach(CatechismPart.allCases) { part in
                        PillarCard(part: part) {
                            selectedPart = part
                        }
                        .tag(part)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .sensoryFeedback(.selection, trigger: focusedPart)
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment:
                        moveFocus(by: 1)
                    case .decrement:
                        moveFocus(by: -1)
                    @unknown default:
                        break
                    }
                }

                pillarPageChrome
                    .padding(.horizontal, 28)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Pillars")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
            .navigationDestination(item: $selectedPart) { part in
                PillarSearchSheet(part: part)
            }
        }
        .tint(ColumnaPalette.bronze)
    }

    private var pillarPageChrome: some View {
        HStack(spacing: 8) {
            ForEach(CatechismPart.allCases) { part in
                Button {
                    withAnimation(.snappy(duration: 0.28)) {
                        focusedPart = part
                    }
                } label: {
                    Capsule()
                        .fill(part == focusedPart ? part.tint : ColumnaPalette.stone)
                        .frame(width: part == focusedPart ? 22 : 8, height: 8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(part.title)
                .accessibilityAddTraits(part == focusedPart ? .isSelected : [])
            }
        }
        .animation(.snappy(duration: 0.28), value: focusedPart)
    }

    private func moveFocus(by offset: Int) {
        let parts = CatechismPart.allCases
        guard let index = parts.firstIndex(of: focusedPart) else { return }
        let next = index + offset
        guard parts.indices.contains(next) else { return }
        withAnimation(.snappy(duration: 0.28)) {
            focusedPart = parts[next]
        }
    }
}

private struct PillarCard: View {
    let part: CatechismPart
    let action: () -> Void

    private var readingCount: Int {
        CatechismCatalog.sittings(in: part).count
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 22) {
                Spacer(minLength: 8)
                PillarGlyph(tint: part.tint)
                Image(systemName: part.symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(part.tint)
                VStack(spacing: 8) {
                    Text(part.title)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ColumnaPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(part.subtitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(part.tint)
                    Text("\(readingCount) readings")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                Spacer(minLength: 8)
                Text("Browse readings")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
            }
            .padding(.vertical, 28)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(part.title), \(part.subtitle), \(readingCount) readings.")
        .accessibilityHint("Opens a searchable list of readings in this part. Swipe left or right to change pillars.")
    }
}

private struct PillarGlyph: View {
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Capsule()
                .fill(tint.opacity(0.95))
                .frame(width: 54, height: 10)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(tint)
                .frame(width: 32, height: 92)
            Capsule()
                .fill(tint.opacity(0.85))
                .frame(width: 62, height: 12)
        }
        .accessibilityHidden(true)
    }
}

private struct SittingGroup: Identifiable {
    let title: String
    var sittings: [CurriculumDay]
    var id: Int { sittings.first?.canonicalDay ?? 0 }
}

private struct PillarSearchSheet: View {
    let part: CatechismPart

    @AppStorage(JourneyProgress.completedCanonicalDaysKey) private var completedCanonicalRaw = ""
    @State private var query = ""
    @State private var presentedLink: CatechismLink?

    private var completedCanonicalDays: Set<Int> {
        _ = completedCanonicalRaw
        return JourneyProgress.completedCanonicalDays()
    }

    private var sittings: [CurriculumDay] {
        CatechismCatalog.sittings(in: part)
    }

    private var filteredSittings: [CurriculumDay] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return sittings }
        return sittings.filter { $0.matchesLookup(needle) }
    }

    private var groupedSittings: [SittingGroup] {
        var groups: [SittingGroup] = []
        for sitting in filteredSittings {
            if var last = groups.last, last.title == sitting.title {
                last.sittings.append(sitting)
                groups[groups.count - 1] = last
            } else {
                groups.append(SittingGroup(title: sitting.title, sittings: [sitting]))
            }
        }
        return groups
    }

    var body: some View {
        List {
            if filteredSittings.isEmpty {
                ContentUnavailableView.search(text: query)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(groupedSittings) { group in
                    Section(group.title) {
                        ForEach(group.sittings) { sitting in
                            sittingRow(sitting)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .scrollContentBackground(.hidden)
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .navigationTitle(part.title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Title or paragraph"
        )
        .fullScreenCover(item: $presentedLink) { link in
            CatechismReaderView(
                url: link.url,
                readingTitle: link.title,
                dayNumber: link.dayNumber,
                canonicalDay: link.canonicalDay
            )
            .presentationBackground(ColumnaPalette.parchment)
        }
        .tint(ColumnaPalette.bronze)
    }

    private func sittingRow(_ sitting: CurriculumDay) -> some View {
        let completed = completedCanonicalDays.contains(sitting.canonicalDay)

        return Button {
            presentedLink = CatechismLink(
                url: CatechismSource.vaticanPage(code: sitting.page),
                title: sitting.title,
                canonicalDay: sitting.canonicalDay
            )
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(completed ? ColumnaPalette.completed : ColumnaPalette.inkMuted)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 4) {
                    Text(sitting.sectionRangeLabel)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.ink)
                    Text(sitting.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ColumnaPalette.inkMuted)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(ColumnaPalette.stone)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(sitting.title), \(sitting.sectionRangeLabel)\(completed ? ", completed" : "")")
        .accessibilityHint("Opens this reading.")
    }
}

private extension CurriculumDay {
    func matchesLookup(_ query: String) -> Bool {
        if title.localizedCaseInsensitiveContains(query) { return true }
        if sectionRangeLabel.localizedCaseInsensitiveContains(query) { return true }
        if part.localizedCaseInsensitiveContains(query) { return true }
        let digits = query.filter(\.isNumber)
        if let paragraph = Int(digits), !digits.isEmpty, digits.count == query.filter({ !$0.isWhitespace }).count {
            return (from...to).contains(paragraph)
        }
        return false
    }
}

#Preview {
    PillarsView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
