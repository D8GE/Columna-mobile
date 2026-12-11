import SwiftUI

struct ReminderTimeEditorSheet: View {
    @Binding var minutes: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.prefersVerticalSheetChrome) private var prefersVerticalSheetChrome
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
                if #available(iOS 27.1, *), prefersVerticalSheetChrome {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm) {
                            confirm()
                        }
                    }
                    .axisBehavior(.verticalPreferred)
                } else {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            confirm()
                        }
                        .fontWeight(.semibold)
                        .buttonStyle(ColumnaTapHapticStyle())
                    }
                }
            }
        }
        .tint(ColumnaPalette.bronze)
        .columnaSheetDetents([.medium])
        .presentationBackground(ColumnaPalette.parchment)
        .onAppear {
            date = DailyReadingNotification.date(from: minutes)
        }
    }

    private func confirm() {
        ColumnaSound.tap.play()
        minutes = DailyReadingNotification.minutes(from: date)
        dismiss()
    }
}
