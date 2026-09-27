//
//  ReminderTimeEditorSheet.swift
//  Columna
//

import SwiftUI

struct ReminderTimeEditorSheet: View {
    @Binding var minutes: Int
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date = .now

    var body: some View {
        NavigationStack {
            DatePicker(
                "Reminder time",
                selection: $date,
                displayedComponents: .hourAndMinute
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .navigationTitle("Reminder time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        ColumnaSound.tap.play()
                        minutes = DailyReadingNotification.minutes(from: date)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .buttonStyle(ColumnaTapHapticStyle())
                }
            }
        }
        .tint(ColumnaPalette.bronze)
        .presentationDetents([.medium])
        .onAppear {
            date = DailyReadingNotification.date(from: minutes)
        }
    }
}
