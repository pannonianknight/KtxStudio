import Foundation

enum KtxPackError: LocalizedError {
    case toktxNotFound
    case packFailed(String)
    case noOutput

    var errorDescription: String? {
        switch self {
        case .toktxNotFound:        return "toktx not found in Binaries or /opt/homebrew/bin"
        case .packFailed(let msg):  return "toktx error: \(msg)"
        case .noOutput:             return "Output file was not created"
        }
    }
}

actor KtxPackService {

    private let toktxPath: String

    init() throws {
        let bundled = Bundle.main.bundlePath + "/Contents/Resources/Binaries/toktx"
        if FileManager.default.fileExists(atPath: bundled) {
            toktxPath = bundled
        } else if FileManager.default.fileExists(atPath: "/opt/homebrew/bin/toktx") {
            toktxPath = "/opt/homebrew/bin/toktx"
        } else {
            throw KtxPackError.toktxNotFound
        }
    }

    func pack(
        inputPNG: URL,
        outputKTX: URL,
        config: PackConfig
    ) async throws {

        var args: [String] = ["--genmipmap", "--linear"]

        switch config.format {
        case .etc1s:
            args += ["--encode", "etc1s", "--clevel", "2", "--qlevel", "\(config.etc1sQuality.rawValue)"]
        case .uastc:
            args += ["--encode", "uastc"]
        case .astc4x4:
            args += ["--encode", "astc", "--astc_blk_d", "4x4", "--astc_quality", "thorough"]
        case .astc6x6:
            args += ["--encode", "astc", "--astc_blk_d", "6x6", "--astc_quality", "thorough"]
        case .uncompressed:
            break
        }

        args += [outputKTX.path, inputPNG.path]

        let result = try await ProcessRunner.run(executable: toktxPath, arguments: args)

        if result.exitCode != 0 {
            throw KtxPackError.packFailed(result.stderr)
        }

        guard FileManager.default.fileExists(atPath: outputKTX.path) else {
            throw KtxPackError.noOutput
        }
    }
}
