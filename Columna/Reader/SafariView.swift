//
//  SafariView.swift
//  Columna
//
//  In-app browser for official CCC pages. Prefer Safari over WKWebView
//  so readers stay on vatican.va with system chrome, Reader, and cookies.
//

import SafariServices
import SwiftUI

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.barCollapsingEnabled = true
        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.preferredControlTintColor = UIColor(red: 0.62, green: 0.42, blue: 0.20, alpha: 1)
        controller.preferredBarTintColor = UIColor(red: 0.09, green: 0.10, blue: 0.13, alpha: 1)
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
