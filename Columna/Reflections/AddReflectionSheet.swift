//
//  AddReflectionSheet.swift
//  Columna
//
//  Compose a note after a sitting and persist it with SwiftData.
//

import SwiftData
import SwiftUI

struct AddReflectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let suggestedTitle: String
    let dayNumber: Int?
    let sourceURLString: String?
    var onSave: (() -> Void)? = nil

    @State private var title: String
    @State private var bodyText: String = ""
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
        self.onSave = onSave
        _title = State(initialValue: suggestedTitle)
    }

    private var canSave: Bool {
        !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
                        .frame(minHeight: 220)
                        .padding(12)
                        .background(ColumnaPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(alignment: .topLeading) {
                            if bodyText.isEmpty {
                                Text("What stayed with you from this sitting?")
                                    .font(.body)
                                    .foregroundStyle(ColumnaPalette.inkMuted)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 20)
                                    .allowsHitTesting(false)
                            }
                        }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("New reflection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Save reflection") { save() }
                    .buttonStyle(ColumnaPrimaryButtonStyle())
                    .disabled(!canSave)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                    .padding(.top, 8)
                    .background(ColumnaPalette.parchment)
            }
        }
        .tint(ColumnaPalette.bronze)
        .onAppear {
            focusedField = .body
        }
    }

    private func save() {
        let trimmedBody = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBody.isEmpty else { return }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = Reflection(
            title: trimmedTitle.isEmpty ? suggestedTitle : trimmedTitle,
            body: trimmedBody,
            dayNumber: dayNumber,
            sourceURLString: sourceURLString
        )
        modelContext.insert(note)
        try? modelContext.save()
        onSave?()
        dismiss()
    }
}

#Preview {
    AddReflectionSheet(suggestedTitle: "The desire for God", dayNumber: 1)
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
