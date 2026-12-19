import SwiftData
import SwiftUI

struct AddReflectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    let suggestedTitle: String
    let dayNumber: Int?
    let sourceURLString: String?
    var existingNote: Reflection? = nil
    var onSave: (() -> Void)? = nil

    @State private var title: String
    @State private var bodyText: String
    @State private var saveErrorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field {
        case title
        case body
    }

    init(
        suggestedTitle: String,
        dayNumber: Int? = nil,
        sourceURLString: String? = nil,
        onSave: (() -> Void)? = nil
    ) {
        self.suggestedTitle = suggestedTitle
        self.dayNumber = dayNumber
        self.sourceURLString = sourceURLString
        self.existingNote = nil
        self.onSave = onSave
        _title = State(initialValue: suggestedTitle)
        _bodyText = State(initialValue: "")
    }

    init(note: Reflection, onSave: (() -> Void)? = nil) {
        self.suggestedTitle = note.title
        self.dayNumber = note.dayNumber
        self.sourceURLString = note.sourceURLString
        self.existingNote = note
        self.onSave = onSave
        _title = State(initialValue: note.title)
        _bodyText = State(initialValue: note.body)
    }

    private var isEditing: Bool { existingNote != nil }

    private var canSave: Bool {
        !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var editorMinHeight: CGFloat {
        verticalSizeClass == .compact ? 140 : 220
    }

    private var contentMaxWidth: CGFloat {
        horizontalSizeClass == .regular ? 560 : .infinity
    }

    private var placeholder: String {
        if dayNumber != nil {
            return "What stayed with you from this sitting?"
        }
        return "A prayer, a thought, or whatever you want to keep."
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("Title", text: $title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.ink)
                        .textFieldStyle(.plain)
                        .focused($focusedField, equals: .title)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(ColumnaPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    TextEditor(text: $bodyText)
                        .font(.body)
                        .foregroundStyle(ColumnaPalette.ink)
                        .scrollContentBackground(.hidden)
                        .focused($focusedField, equals: .body)
                        .frame(minHeight: editorMinHeight)
                        .padding(12)
                        .background(ColumnaPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(alignment: .topLeading) {
                            if bodyText.isEmpty {
                                Text(placeholder)
                                    .font(.body)
                                    .foregroundStyle(ColumnaPalette.inkMuted)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 20)
                                    .allowsHitTesting(false)
                            }
                        }
                }
                .frame(maxWidth: contentMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle(isEditing ? "Edit reflection" : "New reflection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetDismissToolbarItem("Cancel", placement: .cancellationAction) { dismiss() }
            }
            .safeAreaInset(edge: .bottom) {
                Button(isEditing ? "Save changes" : "Save reflection") { save() }
                    .buttonStyle(ColumnaPrimaryButtonStyle())
                    .disabled(!canSave)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                    .padding(.top, 8)
                    .frame(maxWidth: contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .background(ColumnaPalette.parchment)
            }
        }
        .tint(ColumnaPalette.bronze)
        .columnaSheetDetents([.large])
        .presentationBackground(ColumnaPalette.parchment)
        .onAppear {
            focusedField = suggestedTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isEditing
                ? .title
                : .body
        }
        .alert("Couldn’t save this reflection", isPresented: Binding(
            get: { saveErrorMessage != nil },
            set: { if !$0 { saveErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "Your words are still on the page. Try saving again in a moment.")
        }
    }

    private func save() {
        let trimmedBody = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBody.isEmpty else { return }

        let resolvedTitle = ReflectionLibrary.resolvedTitle(title, fallback: suggestedTitle)

        if let existingNote {
            existingNote.title = resolvedTitle
            existingNote.body = trimmedBody
            existingNote.updatedAt = .now
        } else {
            let note = Reflection(
                title: resolvedTitle,
                body: trimmedBody,
                dayNumber: dayNumber,
                sourceURLString: sourceURLString
            )
            modelContext.insert(note)
        }

        do {
            try modelContext.save()
            onSave?()
            dismiss()
        } catch {
            saveErrorMessage = "Your words are still on the page. Try saving again in a moment."
        }
    }
}

#Preview("New") {
    AddReflectionSheet(suggestedTitle: "The desire for God", dayNumber: 1)
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}

#Preview("Blank") {
    AddReflectionSheet(suggestedTitle: "")
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
