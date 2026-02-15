import SwiftUI
import UniformTypeIdentifiers

struct ChannelSlotView: View {

    let label: String
    let color: Color
    @Binding var slot: ChannelSlot

    @State private var isTargeted = false
    @State private var showChannelPicker = false

    private let allowedTypes: [UTType] = [.png, .jpeg, .tiff, .bmp]

    var body: some View {
        VStack(spacing: 6) {

            // Drop zone
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(isTargeted ? color.opacity(0.25) : Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(
                                slot.isEmpty ? Color.secondary.opacity(0.4) : color,
                                lineWidth: slot.isEmpty ? 1 : 2
                            )
                    )

                if let url = slot.sourceURL, let img = NSImage(contentsOf: url) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 100, height: 100)
                        .clipped()
                        .cornerRadius(7)
                        .opacity(0.85)
                } else {
                    VStack(spacing: 4) {
                        Text(label)
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                            .foregroundColor(slot.isEmpty ? Color.secondary : color)
                        Text("drop image")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                // Clear button
                if !slot.isEmpty {
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                slot.sourceURL = nil
                                slot.imageSize = nil
                                slot.isLinear = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.white)
                                    .background(Color.black.opacity(0.5).clipShape(Circle()))
                            }
                            .buttonStyle(.plain)
                            .padding(4)
                        }
                        Spacer()
                    }
                }
            }
            .frame(width: 100, height: 100)
            .onDrop(of: allowedTypes, isTargeted: $isTargeted) { providers in
                handleDrop(providers)
            }
            .onTapGesture {
                openFilePicker()
            }

            // Channel source picker (shown only when image loaded)
            if !slot.isEmpty {
                Picker("", selection: $slot.sourceChannel) {
                    ForEach(RGBAChannel.allCases) { ch in
                        Text(ch.rawValue).tag(ch)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 100)
            } else {
                // Fill value when empty
                HStack(spacing: 4) {
                    Text("fill:")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Picker("", selection: $slot.fillValue) {
                        Text("0").tag(Float(0.0))
                        Text("1").tag(Float(1.0))
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 60)
                }
            }

            // Size indicator
            if let size = slot.imageSize {
                Text("\(Int(size.width))×\(Int(size.height))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Drop handling

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        for type in allowedTypes {
            if provider.hasItemConformingToTypeIdentifier(type.identifier) {
                provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    DispatchQueue.main.async {
                        loadImage(from: url)
                    }
                }
                return true
            }
        }
        return false
    }

    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = allowedTypes
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            loadImage(from: url)
        }
    }

    private func loadImage(from url: URL) {
        slot.sourceURL = url
        if let img = NSImage(contentsOf: url) {
            slot.imageSize = img.size
        }
        // Detect color space from PNG metadata
        slot.isLinear = detectLinear(url: url)
        // Auto-pick channel: for JPEG/grayscale default to luminance
        if let img = NSImage(contentsOf: url),
           img.representations.first is NSBitmapImageRep {
            let rep = img.representations.first as? NSBitmapImageRep
            if rep?.samplesPerPixel == 1 {
                slot.sourceChannel = .luminance
            }
        }
    }

    private func detectLinear(url: URL) -> Bool {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any] else {
            return true // assume linear if unknown
        }
        // PNG gAMA chunk: gamma ~1.0 = linear, ~0.45 = sRGB
        if let png = props["{PNG}"] as? [String: Any],
           let gamma = png["Gamma"] as? Double {
            return gamma > 0.8
        }
        return true
    }
}
