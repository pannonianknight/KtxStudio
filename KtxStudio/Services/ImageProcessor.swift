import Foundation
import AppKit

enum ImageProcessorError: LocalizedError {
    case fileNotFound(URL)
    case magickNotFound
    case processFailed(String)
    case invalidNormalVectors

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let url):    return "File not found: \(url.lastPathComponent)"
        case .magickNotFound:           return "ImageMagick (magick) not found in Binaries"
        case .processFailed(let msg):   return "Process error: \(msg)"
        case .invalidNormalVectors:     return "Normal map contains invalid vectors — B channel clamped to 0"
        }
    }
}

struct ProcessWarning {
    let message: String
}

actor ImageProcessor {

    private let magickPath: String

    init() throws {
        // Look for bundled binary first, then fall back to homebrew
        let bundled = Bundle.main.bundlePath + "/Contents/Resources/Binaries/magick"
        if FileManager.default.fileExists(atPath: bundled) {
            magickPath = bundled
        } else if FileManager.default.fileExists(atPath: "/opt/homebrew/bin/magick") {
            magickPath = "/opt/homebrew/bin/magick"
        } else {
            throw ImageProcessorError.magickNotFound
        }
    }

    // MARK: - Public

    /// Merge channel slots into a single RGBA PNG at target size.
    /// Returns (outputURL, warnings)
    func mergeChannels(
        config: PackConfig,
        tempDir: URL
    ) async throws -> (URL, [ProcessWarning]) {

        var warnings: [ProcessWarning] = []
        let size = config.outputSize.rawValue
        let outputPNG = tempDir.appendingPathComponent("ktx_merged.png")

        // Build per-channel temp images
        let rImg = try await extractChannel(config.r, size: size, tempName: "ch_r.png", tempDir: tempDir, warnings: &warnings)
        let gImg = try await extractChannel(config.g, size: size, tempName: "ch_g.png", tempDir: tempDir, warnings: &warnings)
        let bImg: URL

        if config.reconstructNormalB {
            bImg = try await reconstructNormalZ(rImg: rImg, gImg: gImg, size: size, tempDir: tempDir, warnings: &warnings)
        } else {
            bImg = try await extractChannel(config.b, size: size, tempName: "ch_b.png", tempDir: tempDir, warnings: &warnings)
        }

        let aImg = try await extractChannel(config.a, size: size, tempName: "ch_a.png", tempDir: tempDir, warnings: &warnings)

        // Merge RGBA
        try await combineRGBA(r: rImg, g: gImg, b: bImg, a: aImg, output: outputPNG)

        return (outputPNG, warnings)
    }

    // MARK: - Channel extraction

    private func extractChannel(
        _ slot: ChannelSlot,
        size: Int,
        tempName: String,
        tempDir: URL,
        warnings: inout [ProcessWarning]
    ) async throws -> URL {

        let output = tempDir.appendingPathComponent(tempName)

        if slot.isEmpty {
            // Fill with constant
            let fill = Int(slot.fillValue * 255)
            let args = [
                "-size", "\(size)x\(size)",
                "xc:gray(\(fill))",
                "-depth", "8",
                output.path
            ]
            try await runMagick(args)
            return output
        }

        guard let src = slot.sourceURL else {
            throw ImageProcessorError.fileNotFound(URL(fileURLWithPath: ""))
        }

        // Check color space mismatch
        if let isLinear = slot.isLinear, !isLinear {
            warnings.append(ProcessWarning(message: "⚠ \(src.lastPathComponent): tagged sRGB — verify it's correct for this channel"))
        }

        let resizeFlag = slot.resample == .nearest ? "Point" : "Lanczos2"
        let channelArg = magickChannelArg(slot.sourceChannel)

        let args = [
            src.path,
            "-channel", channelArg,
            "-separate",
            "-filter", resizeFlag,
            "-resize", "\(size)x\(size)!",
            "-depth", "8",
            output.path
        ]
        try await runMagick(args)
        return output
    }

    // MARK: - Normal B reconstruction (Z = sqrt(1 - R² - G²))

    private func reconstructNormalZ(
        rImg: URL,
        gImg: URL,
        size: Int,
        tempDir: URL,
        warnings: inout [ProcessWarning]
    ) async throws -> URL {

        let output = tempDir.appendingPathComponent("ch_b_reconstructed.png")

        // fx expression: normalize R,G to [-1,1], compute Z, remap to [0,1]
        // R_n = r*2-1, G_n = g*2-1
        // Z = sqrt(max(0, 1 - R_n^2 - G_n^2))
        // output = (Z + 1) / 2
        let fx = "rn=(u[0]*2-1); gn=(u[1]*2-1); sq=1-rn*rn-gn*gn; z=sqrt(max(0,sq)); (z+1)/2"

        let args = [
            rImg.path,
            gImg.path,
            "-fx", fx,
            "-depth", "8",
            output.path
        ]
        try await runMagick(args)

        warnings.append(ProcessWarning(message: "ℹ B channel reconstructed from R,G (Z = √(1−R²−G²))"))
        return output
    }

    // MARK: - Combine 4 grayscale images into RGBA

    private func combineRGBA(r: URL, g: URL, b: URL, a: URL, output: URL) async throws {
        // First combine RGB
        let rgbTemp = output.deletingLastPathComponent().appendingPathComponent("ktx_rgb_temp.png")
        let argsRGB = [r.path, g.path, b.path, "-combine", "-depth", "8", rgbTemp.path]
        try await runMagick(argsRGB)

        // Then add alpha
        let argsAlpha = [
            rgbTemp.path,
            "(",
            a.path,
            ")",
            "-alpha", "off",
            "-compose", "CopyAlpha",
            "-composite",
            output.path
        ]
        try await runMagick(argsAlpha)
    }

    // MARK: - Helpers

    private func magickChannelArg(_ channel: RGBAChannel) -> String {
        switch channel {
        case .r:         return "Red"
        case .g:         return "Green"
        case .b:         return "Blue"
        case .a:         return "Alpha"
        case .luminance: return "Gray"
        }
    }

    private func runMagick(_ args: [String]) async throws {
        let magickEnv: [String: String] = [
            "MAGICK_HOME":           "/opt/homebrew",
            "MAGICK_CONFIGURE_PATH": "/opt/homebrew/etc/ImageMagick-7",
            "DYLD_LIBRARY_PATH":     "/opt/homebrew/lib"
        ]
        let result = try await ProcessRunner.run(executable: magickPath, arguments: args, extraEnv: magickEnv)
        if result.exitCode != 0 {
            throw ImageProcessorError.processFailed(result.stderr)
        }
    }
}
