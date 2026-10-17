import AudioToolbox

enum ColumnaSound {
    case tap
    case complete

    func play() {
        AudioServicesPlaySystemSound(id)
    }

    private var id: SystemSoundID {
        switch self {
        case .tap: 1104
        case .complete: 1394
        }
    }
}
