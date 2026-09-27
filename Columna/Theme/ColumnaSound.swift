//
//  ColumnaSound.swift
//  Columna
//
//  Short sounds Apple already ships with iOS. They follow the Ring/Silent
//  switch and the system volume, and they do not need bundled audio files.
//

import AudioToolbox

enum ColumnaSound {
    /// Keyboard key click.
    case tap
    /// Apple Pay success tone, used when a sitting is finished.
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
