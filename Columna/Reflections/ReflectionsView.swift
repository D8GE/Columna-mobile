import SwiftData
import SwiftUI

struct ReflectionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Query(sort: \Reflection.createdAt, order: .reverse) private var notes: [Reflection]

    @State private var composer: ReflectionComposer?
    @State private var isSearching = false
    @State private var query = ""
    @State private var renamingNote: Reflection?
    @State private var renameText = ""
    @State private var pendingDelete: Reflection?
    @State private var actionErrorMessage: String?

    private var displayedNotes: [Reflection] {
        ReflectionLibrary.sorted(
            notes.filter { ReflectionLibrary.matches(title: $0.title, body: $0.body, query: query) }
        )
    }

    private var contentMaxWidth: CGFloat {
        horizontalSizeClass == .regular ? 640 : .infinity
    }

    private var isCompactHeight: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        NavigationStack {
            Group {
                if notes.isEmpty {
                    emptyState
                } else if displayedNotes.isEmpty {
                    searchEmptyState
                } else {
                    notesList
                }
            }
            .frame(maxWidth: contentMaxWidth)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Reflections")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isSearching = true
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel("Search reflections")
                    .accessibilityHint("Finds a reflection by its title or words.")
                    .disabled(notes.isEmpty)
                }
                .preferVerticalBar()

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        composer = .create
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("New reflection")
                    .accessibilityHint("Opens a page where you can write a prayer or reflection.")
                }
                .preferVerticalBar()
            }
            .modifier(ReflectionsSearchModifier(isPresented: $isSearching, query: $query))
            .onChange(of: isSearching) { _, searching in
                if !searching { query = "" }
            }
        }
        .sheet(item: $composer) { composer in
            switch composer {
            case .create:
                AddReflectionSheet(suggestedTitle: "")
            case .edit(let note):
                AddReflectionSheet(note: note)
            }
        }
        .alert("Rename reflection", isPresented: Binding(
            get: { renamingNote != nil },
            set: { if !$0 { renamingNote = nil } }
        )) {
            TextField("Title", text: $renameText)
            Button("Save") { commitRename() }
            Button("Cancel", role: .cancel) {
                renamingNote = nil
            }
        } message: {
            Text("Give this reflection a name you’ll recognize later.")
        }
        .alert(
            "Delete this reflection?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            )
        ) {
            Button("Delete", role: .destructive) {
                if let pendingDelete {
                    delete(pendingDelete)
                }
            }
            Button("Keep it", role: .cancel) {
                pendingDelete = nil
            }
        } message: {
            Text("It will be removed from this iPhone.")
        }
        .alert("Couldn’t update reflections", isPresented: Binding(
            get: { actionErrorMessage != nil },
            set: { if !$0 { actionErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { actionErrorMessage = nil }
        } message: {
            Text(actionErrorMessage ?? "Please try that again in a moment.")
        }
    }

    private var emptyState: some View {
        VStack(spacing: isCompactHeight ? 10 : 16) {
            Spacer(minLength: isCompactHeight ? 12 : 40)
            Image(systemName: "note.text")
                .font(.system(size: isCompactHeight ? 32 : 44, weight: .medium))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
                .symbolRenderingMode(.hierarchical)
            Text("A quiet place for your words")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
                .multilineTextAlignment(.center)
            Text("Keep a nightly prayer, a thought from a sitting, or anything you want close. Tap plus when you’re ready to write.")
                .font(.body)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, isCompactHeight ? 20 : 32)
            Spacer(minLength: isCompactHeight ? 12 : 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var searchEmptyState: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 40)
            Image(systemName: "magnifyingglass")
                .font(.system(size: 40, weight: .medium))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
                .symbolRenderingMode(.hierarchical)
            Text("Nothing matched those words")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
            Text("Try a title, or a phrase you remember writing.")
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
            ForEach(displayedNotes) { note in
                ReflectionCard(note: note) {
                    composer = .edit(note)
                }
                .contextMenu {
                    Button {
                        renameText = note.title
                        renamingNote = note
                    } label: {
                        Label("Rename", systemImage: "pencil")
                    }
                    Button {
                        togglePin(note)
                    } label: {
                        Label(note.isPinned ? "Unpin" : "Pin", systemImage: note.isPinned ? "pin.slash" : "pin")
                    }
                    Button(role: .destructive) {
                        pendingDelete = note
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .softTopScrollEdge()
        .scrollContentBackground(.hidden)
    }

    private func commitRename() {
        guard let renamingNote else { return }
        renamingNote.rename(to: renameText)
        persist("That new name couldn’t be saved. The old title is still here.")
        self.renamingNote = nil
    }

    private func togglePin(_ note: Reflection) {
        note.setPinned(!note.isPinned)
        persist("This reflection couldn’t be pinned just now. Please try again.")
    }

    private func delete(_ note: Reflection) {
        modelContext.delete(note)
        persist("This reflection couldn’t be deleted just now. Please try again.")
        pendingDelete = nil
    }

    private func persist(_ failureMessage: String) {
        do {
            try modelContext.save()
        } catch {
            actionErrorMessage = failureMessage
        }
    }
}

private struct ReflectionsSearchModifier: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var query: String

    func body(content: Content) -> some View {
        if isPresented {
            content.searchable(
                text: $query,
                isPresented: $isPresented,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Title or words"
            )
        } else {
            content
        }
    }
}

private enum ReflectionComposer: Identifiable {
    case create
    case edit(Reflection)

    var id: String {
        switch self {
        case .create:
            return "create"
        case .edit(let note):
            return String(describing: note.persistentModelID)
        }
    }
}

private struct ReflectionCard: View {
    let note: Reflection
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if note.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ColumnaPalette.bronzeDeep)
                            .accessibilityHidden(true)
                    }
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
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Opens this reflection so you can edit it. Touch and hold for rename, pin, or delete.")
    }

    private var accessibilityLabel: String {
        let pin = note.isPinned ? "Pinned, " : ""
        return "\(pin)\(note.title), \(note.preview)"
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

#Preview {
    ReflectionsView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
