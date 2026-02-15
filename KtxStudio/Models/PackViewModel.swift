import Foundation
import SwiftUI

struct PackResult {
    let success: Bool
    let message: String
}

@MainActor
class PackViewModel: ObservableObject {

    @Published var config = PackConfig()
    @Published var warnings: [ProcessWarning] = []
    @Published var isPacking = false
    @Published var statusMessage = ""
    @Published var lastResult: PackResult?

    var canPack: Bool {
        !isPacking &&
        config.outputURL != nil &&
        !config.slots.allSatisfy(\.isEmpty)
    }

    // MARK: - Pack

    func pack() async {
        guard let outputURL = config.outputURL else { return }

        isPacking = true
        lastResult = nil
        warnings = []
        statusMessage = "Preparing…"

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("KtxStudio_\(UUID().uuidString)")

        do {
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

            statusMessage = "Processing channels…"
            let processor = try ImageProcessor()
            let (mergedPNG, newWarnings) = try await processor.mergeChannels(config: config, tempDir: tempDir)
            warnings = newWarnings

            statusMessage = "Encoding \(config.format.rawValue)…"
            let packer = try KtxPackService()
            try await packer.pack(inputPNG: mergedPNG, outputKTX: outputURL, config: config)

            let size = (try? FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? Int) ?? 0
            let kb = size / 1024
            let msg = kb > 1024 ? String(format: "%.1f MB", Double(size) / 1_048_576) : "\(kb) KB"

            lastResult = PackResult(success: true, message: "Done — \(msg)")
            statusMessage = ""

        } catch {
            lastResult = PackResult(success: false, message: error.localizedDescription)
            statusMessage = ""
        }

        // Cleanup temp
        try? FileManager.default.removeItem(at: tempDir)
        isPacking = false
    }

    // MARK: - Output picker

    func chooseOutput() {
        let ext = config.format.fileExtension
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.init(filenameExtension: ext) ?? .data]
        panel.nameFieldStringValue = "packed.\(ext)"
        panel.canCreateDirectories = true
        if panel.runModal() == .OK {
            config.outputURL = panel.url
        }
    }
}
