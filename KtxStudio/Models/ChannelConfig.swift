import Foundation
import UniformTypeIdentifiers

enum RGBAChannel: String, CaseIterable, Identifiable {
    case r = "R"
    case g = "G"
    case b = "B"
    case a = "A"
    case luminance = "Lum"

    var id: String { rawValue }
}

enum ETC1SQuality: Int, CaseIterable, Identifiable {
    case low    = 64
    case medium = 128
    case high   = 192
    case ultra  = 255

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .low:   return "Low"
        case .medium: return "Med"
        case .high:  return "High"
        case .ultra: return "Ultra"
        }
    }
}

enum KtxFormat: String, CaseIterable, Identifiable {
    case etc1s       = "ETC1S"
    case uastc       = "UASTC"
    case uncompressed = "Uncompressed"

    var id: String { rawValue }

    var description: String {
        switch self {
        case .etc1s:        return "Small — mobile optimized"
        case .uastc:        return "High quality — larger file"
        case .uncompressed: return "Raw RGBA8 — no compression"
        }
    }
}

enum OutputSize: Int, CaseIterable, Identifiable {
    case s256  = 256
    case s512  = 512
    case s1024 = 1024
    case s2048 = 2048
    case s4096 = 4096

    var id: Int { rawValue }
    var label: String { "\(rawValue)×\(rawValue)" }
}

enum ResampleMode: String, CaseIterable, Identifiable {
    case lanczos  = "Lanczos"
    case nearest  = "Nearest"

    var id: String { rawValue }
}

struct ChannelSlot: Identifiable {
    let id: UUID = UUID()
    var label: String           // "R", "G", "B", "A"
    var sourceURL: URL?
    var sourceChannel: RGBAChannel = .r
    var fillValue: Float = 0.0  // used when sourceURL is nil
    var resample: ResampleMode = .lanczos

    // detected from file
    var imageSize: CGSize?
    var isLinear: Bool?

    var isEmpty: Bool { sourceURL == nil }
}

struct PackConfig {
    var r: ChannelSlot = ChannelSlot(label: "R")
    var g: ChannelSlot = ChannelSlot(label: "G")
    var b: ChannelSlot = ChannelSlot(label: "B")
    var a: ChannelSlot = ChannelSlot(label: "A")

    var outputSize: OutputSize = .s1024
    var format: KtxFormat = .etc1s
    var etc1sQuality: ETC1SQuality = .medium
    var reconstructNormalB: Bool = false

    var outputURL: URL?

    var slots: [ChannelSlot] { [r, g, b, a] }
}
