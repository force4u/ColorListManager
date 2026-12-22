import SwiftUI
import Combine
import AppKit
import ImageIO

enum ColorPaletteStatus: String {
    case active = "稼働中"
    case stopped = "停止中"
}

enum PaletteFileKind: Hashable {
    case clr
    case tiff

    var symbolName: String {
        switch self {
        case .clr:
            return "swatchpalette.fill"
        case .tiff:
            return "paintpalette"
        }
    }
}

struct ColorPaletteItem: Identifiable, Hashable {
    let id: String
    let url: URL
    let name: String
    let kind: PaletteFileKind
    let colorMode: String
    let status: ColorPaletteStatus
}

@MainActor
final class ColorsManagerViewModel: ObservableObject {
    @Published var items: [ColorPaletteItem] = []
    @Published var selection: Set<ColorPaletteItem.ID> = []

    private let fileManager = FileManager.default
    private let supportedExtensions: Set<String> = ["clr", "tiff", "tif"]

    private var activeDirURL: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Colors", isDirectory: true)
    }

    private var removedDirURL: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Colors (Removed)", isDirectory: true)
    }

    init() {
        ensureDirectoriesExist()
        reload()
    }

    func ensureDirectoriesExist() {
        for dir in [activeDirURL, removedDirURL] {
            if !fileManager.fileExists(atPath: dir.path) {
                try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            }
        }
    }

    func reload() {
        ensureDirectoriesExist()

        let previousSelectionIDs = selection
        var collected: [ColorPaletteItem] = []

        collected.append(contentsOf: scanDirectory(activeDirURL, status: .active))
        collected.append(contentsOf: scanDirectory(removedDirURL, status: .stopped))

        collected.sort { lhs, rhs in
            lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }

        items = collected
        let validIDs = Set(collected.map(\.id))
        selection = previousSelectionIDs.intersection(validIDs)
    }

    func stopSelected() {
        let targets = selectedItems.filter { $0.status == .active }
        guard !targets.isEmpty else { return }

        ensureDirectoriesExist()
        for item in targets {
            let destination = uniqueSpaceNumberedURL(for: item.url.lastPathComponent, in: removedDirURL)
            try? fileManager.moveItem(at: item.url, to: destination)
        }
        reload()
    }

    func loadSelected() {
        let targets = selectedItems.filter { $0.status == .stopped }
        guard !targets.isEmpty else { return }

        ensureDirectoriesExist()
        for item in targets {
            let destination = uniqueSpaceNumberedURL(for: item.url.lastPathComponent, in: activeDirURL)
            try? fileManager.moveItem(at: item.url, to: destination)
        }
        reload()
    }

    func trashSelected() {
        let targets = selectedItems
        guard !targets.isEmpty else { return }

        for item in targets {
            try? fileManager.trashItem(at: item.url, resultingItemURL: nil)
        }
        selection.subtract(targets.map(\.id))
        reload()
    }

    func openColorPicker() {
        let panel = NSColorPanel.shared
        panel.showsAlpha = true
        panel.mode = .colorList
        panel.orderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func openColorsFolder() {
        ensureDirectoriesExist()
        NSWorkspace.shared.open(activeDirURL)
    }

    private var selectedItems: [ColorPaletteItem] {
        items.filter { selection.contains($0.id) }
    }

    private func scanDirectory(_ directoryURL: URL, status: ColorPaletteStatus) -> [ColorPaletteItem] {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return urls.compactMap { url in
            let ext = url.pathExtension.lowercased()
            guard supportedExtensions.contains(ext) else { return nil }

            let kind: PaletteFileKind = (ext == "clr") ? .clr : .tiff
            let modeText: String

            switch kind {
            case .clr:
                modeText = inspectColorListMode(at: url)
            case .tiff:
                modeText = inspectTIFFColorMode(at: url)
            }

            return ColorPaletteItem(
                id: url.path,
                url: url,
                name: url.lastPathComponent,
                kind: kind,
                colorMode: modeText,
                status: status
            )
        }
    }

    private func inspectColorListMode(at url: URL) -> String {
        let listName = url.deletingPathExtension().lastPathComponent
        guard let colorList = NSColorList(name: listName, fromFile: url.path) else {
            return "-"
        }

        let keys = colorList.allKeys
        guard !keys.isEmpty else {
            return "-"
        }

        var modes = Set<String>()
        for key in keys {
            guard let color = colorList.color(withKey: key) else { continue }
            modes.insert(classifyColorSpace(color))
        }

        if modes.isEmpty {
            return "-"
        } else if modes.count == 1, let only = modes.first {
            return only
        } else {
            return "混在 (\(modes.sorted().joined(separator: "/")))"
        }
    }

    private func inspectTIFFColorMode(at url: URL) -> String {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return "-"
        }

        if let rawModel = props[kCGImagePropertyColorModel],
                   CFGetTypeID(rawModel as CFTypeRef) == CFStringGetTypeID() {
                    let model = rawModel as! CFString
                    switch model {
                    case kCGImagePropertyColorModelRGB:
                        return "RGB"
                    case kCGImagePropertyColorModelCMYK:
                        return "CMYK"
                    case kCGImagePropertyColorModelGray:
                        return "Gray"
                    default:
                        return model as String
                    }
                }

        if let data = try? Data(contentsOf: url),
                   let rep = NSBitmapImageRep(data: data) {
                    let name = rep.colorSpaceName
                    if name == .deviceCMYK { return "CMYK" }
                    if name == .deviceRGB || name == .calibratedRGB { return "RGB" }
                    if name == .deviceWhite || name == .calibratedWhite { return "Gray" }
                }

        return "-"
    }

    private func classifyColorSpace(_ color: NSColor) -> String {
        let converted = color.usingColorSpace(.deviceCMYK)
        let csType = color.colorSpace.colorSpaceModel

        switch csType {
        case .rgb:
            return "RGB"
        case .cmyk:
            return "CMYK"
        case .gray:
            return "Gray"
        default:
            if converted != nil, color.colorSpace.colorSpaceModel != .rgb {
                return "CMYK"
            }
            if let rgbColor = color.usingColorSpace(.sRGB) {
                _ = rgbColor
                return "RGB"
            }
            return "その他"
        }
    }

    private func uniqueSpaceNumberedURL(for fileName: String, in destinationDir: URL) -> URL {
        let baseURL = destinationDir.appendingPathComponent(fileName)
        if !fileManager.fileExists(atPath: baseURL.path) {
            return baseURL
        }

        let nsName = fileName as NSString
        let stem = nsName.deletingPathExtension
        let ext = nsName.pathExtension

        var index = 2
        while true {
            let candidateName: String
            if ext.isEmpty {
                candidateName = "\(stem) \(index)"
            } else {
                candidateName = "\(stem) \(index).\(ext)"
            }
            let candidateURL = destinationDir.appendingPathComponent(candidateName)
            if !fileManager.fileExists(atPath: candidateURL.path) {
                return candidateURL
            }
            index += 1
        }
    }
}

struct ContentView: View {
    @StateObject private var viewModel = ColorsManagerViewModel()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button("停止") {
                    viewModel.stopSelected()
                }
                .disabled(viewModel.selection.isEmpty)

                Button("ロード") {
                    viewModel.loadSelected()
                }
                .disabled(viewModel.selection.isEmpty)

                Button("ゴミ箱へ入れる") {
                    viewModel.trashSelected()
                }
                .disabled(viewModel.selection.isEmpty)

                Button("カラーピッカーを起動") {
                    viewModel.openColorPicker()
                }
                Spacer()

                Button("フォルダを開く") {
                    viewModel.openColorsFolder()
                }
            }
            .padding(12)

            Divider()

            List(selection: $viewModel.selection) {
                ForEach(viewModel.items) { item in
                    HStack(spacing: 12) {
                        Image(systemName: item.kind.symbolName)
                            .font(.system(size: 18))
                            .foregroundStyle(
                                item.status == .active
                                    ? AnyShapeStyle(.tint)
                                    : AnyShapeStyle(.secondary.opacity(0.45))
                            )
                            .frame(width: 24, height: 24)

                        Text(item.name)
                            .lineLimit(1)

                        Spacer()

                        Text(item.colorMode)
                            .foregroundStyle(.secondary)
                            .frame(width: 110, alignment: .trailing)

                        Text(item.status.rawValue)
                            .foregroundStyle(item.status == .active ? .primary : .secondary)
                            .frame(width: 64, alignment: .trailing)
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                    .tag(item.id)
                }
            }
        }
        .frame(minWidth: 620, minHeight: 360)
        .onDisappear {
            NSApplication.shared.terminate(nil)
        }
    }
}

#Preview {
    ContentView()
}
