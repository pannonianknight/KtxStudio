import SwiftUI

struct ContentView: View {

    @StateObject private var vm = PackViewModel()

    var body: some View {
        VStack(spacing: 0) {

            // Header
            HStack {
                Text("KTX Studio")
                    .font(.title2).bold()
                Spacer()
                Text("Channel Packer")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider()

            ScrollView {
                VStack(spacing: 20) {

                    // Channel slots
                    channelSlotsSection

                    Divider()

                    // Options
                    outputOptionsSection

                    // Warnings
                    if !vm.warnings.isEmpty {
                        warningsSection
                    }

                    Divider()

                    // Pack button + output
                    packSection
                }
                .padding(20)
            }
        }
        .frame(minWidth: 520, minHeight: 600)
    }

    // MARK: - Sections

    private var channelSlotsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Channels", systemImage: "square.3.layers.3d")

            HStack(spacing: 16) {
                ChannelSlotView(label: "R", color: .red,   slot: $vm.config.r)
                ChannelSlotView(label: "G", color: .green, slot: $vm.config.g)
                ChannelSlotView(label: "B", color: .blue,  slot: $vm.config.b)
                ChannelSlotView(label: "A", color: .gray,  slot: $vm.config.a)
            }

            // Reconstruct B toggle
            Toggle(isOn: $vm.config.reconstructNormalB) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reconstruct B from R,G")
                        .font(.callout)
                    Text("Z = √(1 − R² − G²)  —  for packed normal maps")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .disabled(vm.config.r.isEmpty || vm.config.g.isEmpty)
        }
    }

    private var outputOptionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Output", systemImage: "gearshape")

            HStack(spacing: 20) {
                // Output size
                VStack(alignment: .leading, spacing: 4) {
                    Text("Size").font(.caption).foregroundColor(.secondary)
                    Picker("", selection: $vm.config.outputSize) {
                        ForEach(OutputSize.allCases) { s in
                            Text(s.label).tag(s)
                        }
                    }
                    .frame(width: 130)
                }

                // Format
                VStack(alignment: .leading, spacing: 4) {
                    Text("Format").font(.caption).foregroundColor(.secondary)
                    Picker("", selection: $vm.config.format) {
                        ForEach(KtxFormat.allCases) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .frame(width: 160)
                }

                Spacer()
            }

            // ETC1S quality picker
            if vm.config.format == .etc1s {
                HStack(spacing: 8) {
                    Text("Quality").font(.caption).foregroundColor(.secondary)
                    Picker("", selection: $vm.config.etc1sQuality) {
                        ForEach(ETC1SQuality.allCases) { q in
                            Text(q.label).tag(q)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }
            }

            // Format description + output extension badge
            HStack(spacing: 6) {
                Text(vm.config.format.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text(".\(vm.config.format.fileExtension)")
                    .font(.caption.monospaced())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.15))
                    .cornerRadius(4)
            }
        }
    }

    private var warningsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(vm.warnings, id: \.message) { warning in
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.yellow)
                        .font(.caption)
                    Text(warning.message)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(10)
        .background(Color.yellow.opacity(0.08))
        .cornerRadius(8)
    }

    private var packSection: some View {
        VStack(spacing: 12) {
            if vm.isPacking {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(vm.statusMessage).font(.callout).foregroundColor(.secondary)
                }
            } else if let result = vm.lastResult {
                resultRow(result)
            }

            HStack(spacing: 12) {
                Button("Choose Output…") {
                    vm.chooseOutput()
                }

                Button {
                    Task { await vm.pack() }
                } label: {
                    Label("Pack to KTX2", systemImage: "square.and.arrow.down.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!vm.canPack)
            }

            if let url = vm.config.outputURL {
                Text(url.path)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private func resultRow(_ result: PackResult) -> some View {
        HStack(spacing: 10) {
            Image(systemName: result.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(result.success ? .green : .red)
            Text(result.message)
                .font(.callout)
            if result.success {
                Spacer()
                Button("Show in Finder") {
                    if let url = vm.config.outputURL {
                        NSWorkspace.shared.selectFile(url.path, inFileViewerRootedAtPath: "")
                    }
                }
                .buttonStyle(.link)
                .font(.caption)
            }
        }
        .padding(8)
        .background(result.success ? Color.green.opacity(0.08) : Color.red.opacity(0.08))
        .cornerRadius(8)
    }
}

// MARK: - Small helpers

struct SectionHeader: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
    }
}
