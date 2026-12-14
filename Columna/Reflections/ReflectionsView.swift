import SwiftData
import SwiftUI

struct ReflectionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Reflection.createdAt, order: .reverse) private var notes: [Reflection]
    @State private var selectedNote: Reflection?

    var body: some View {
        NavigationStack {
            Group {
                if notes.isEmpty {
                    emptyState
                } else {
                    notesList
                }
            }
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Reflections")
            .navigationBarTitleDisplayMode(.large)
        }
        .sheet(item: $selectedNote) { note in
            ReflectionDetailView(note: note)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 40)
            Image(systemName: "note.text")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
                .symbolRenderingMode(.hierarchical)
            Text("No reflections yet")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
            Text("When you finish a sitting, add a reflection and it will live here.")
                .font(.body)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer(minLength: 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var notesList: some View {
        List {
            ForEach(notes) { note in
                ReflectionCard(note: note) {
                    selectedNote = note
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .onDelete(perform: deleteNotes)
        }
        .listStyle(.plain)
        .softTopScrollEdge()
        .scrollContentBackground(.hidden)
    }

    private func deleteNotes(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(notes[index])
        }
        try? modelContext.save()
    }
}

private struct ReflectionCard: View {
    let note: Reflection
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(note.title)
                        .font(.headline)
                        .foregroundStyle(ColumnaPalette.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 12)
                    Text(note.createdAt, format: .dateTime.month(.abbreviated).day())
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }

                Text(note.preview)
                    .font(.subheadline)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ColumnaPalette.surface)
            )
        }
        .buttonStyle(ReflectionCardButtonStyle())
        .accessibilityLabel("\(note.title), \(note.preview)")
    }
}

private struct ReflectionCardButtonStyle: ButtonStyle {
    private let lipDepth: CGFloat = 4
    private let cornerRadius: CGFloat = 22

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? lipDepth : 0)
            .padding(.bottom, lipDepth)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(ColumnaPalette.stone)
            }
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

private struct ReflectionDetailView: View {
    let note: Reflection
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(note.createdAt, format: .dateTime.month(.wide).day().year())
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ColumnaPalette.inkMuted)

                    Text(note.body)
                        .font(.body)
                        .foregroundStyle(ColumnaPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle(note.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetDismissToolbarItem(placement: .topBarTrailing) { dismiss() }
            }
        }
        .tint(ColumnaPalette.bronze)
        .columnaSheetDetents([.medium, .large])
        .presentationBackground(ColumnaPalette.parchment)
    }
}

#Preview {
    ReflectionsView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
