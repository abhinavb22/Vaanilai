import SwiftUI
import AppKit
import WidgetKit
import UniformTypeIdentifiers

/// The Customize tab: pick a language, edit the words, and choose a picture for each condition.
struct CustomizeView: View {
    @State private var content = WidgetContent.load()
    @State private var pictureVersion = 0      // bumps to refresh thumbnails after a change
    @State private var updatedNote = false
    @State private var searchText = ""
    @State private var results: [WeatherDataModel.Place] = []
    @State private var searching = false
    @State private var searchProblem: String?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    locationSection
                    languageSection
                    wordsSection
                    picturesSection
                }
                .padding(24)
            }
            Divider()
            HStack {
                Text(updatedNote ? "Widget updated." : "Changes are saved as you make them.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Update widget now") { updateWidget() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .frame(minWidth: 620, minHeight: 500)
    }

    // MARK: Location

    private var locationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Location").font(.title2.bold())
            if let place = content.location {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(place.name).font(.headline)
                        Text(place.stationID.map { "Real readings from US weather station \($0), Open-Meteo as backup" }
                             ?? "Weather from Open-Meteo")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: { Image(systemName: "mappin.and.ellipse") }
            } else {
                Text("Choose where to show the weather for.").foregroundStyle(.secondary)
            }
            HStack {
                TextField("Search for a city", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 380)
                    .onSubmit { Task { await search() } }
                Button("Search") { Task { await search() } }
                    .disabled(searchText.trimmingCharacters(in: .whitespaces).isEmpty || searching)
                if searching { ProgressView().controlSize(.small) }
            }
            if let searchProblem { Text(searchProblem).font(.callout).foregroundStyle(.secondary) }
            if !results.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(results) { place in
                        Button { Task { await choose(place) } } label: {
                            HStack {
                                Text(place.label)
                                Spacer()
                                Text(String(format: "%.2f, %.2f", place.latitude, place.longitude))
                                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 6).padding(.horizontal, 10)
                        }
                        .buttonStyle(.plain)
                        Divider()
                    }
                }
                .frame(maxWidth: 520)
                .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func search() async {
        let text = searchText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        searching = true
        defer { searching = false }
        searchProblem = nil
        do {
            results = try await WeatherDataModel.searchPlaces(text)
            if results.isEmpty { searchProblem = "No places found for “\(text)”." }
        } catch {
            results = []
            searchProblem = "Search isn't working right now (\(error.localizedDescription))."
        }
    }

    private func choose(_ place: WeatherDataModel.Place) async {
        searching = true
        defer { searching = false }
        // In the US, find the nearest weather station for real readings.
        let station = place.country_code == "US"
            ? await WeatherDataModel.nearestStation(latitude: place.latitude, longitude: place.longitude)
            : nil
        content.location = SavedLocation(name: place.label, latitude: place.latitude,
                                         longitude: place.longitude, stationID: station, timezone: place.timezone)
        results = []
        searchText = ""
        updateWidget()
        NotificationCenter.default.post(name: .vaanilaiLocationChanged, object: nil)
    }

    // MARK: Language

    private var languageSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Language").font(.title2.bold())
            Picker("Words on the widget are in", selection: $content.language) {
                // Grouped by region, in the menu's own sections.
                ForEach(Language.Region.allCases, id: \.self) { region in
                    let langs = Language.allCases.filter { $0.region == region }
                    if region == .main {
                        ForEach(langs) { Text($0.name).tag($0) }
                    } else {
                        Section(region.rawValue) {
                            ForEach(langs) { Text($0.name).tag($0) }
                        }
                    }
                }
            }
            .frame(maxWidth: 380)
            .onChange(of: content.language) { content.save() }
        }
    }

    // MARK: Words

    private var wordsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Words").font(.title2.bold())
                Spacer()
                Button("Reset \(content.language.shortName) words") {
                    content.words[content.language.rawValue] = nil
                    content.save()
                }
            }
            Text("Leave a box empty to use the starting word shown in grey.")
                .foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                ForEach(LabelKey.allCases) { key in
                    GridRow {
                        Text(key.englishName)
                            .foregroundStyle(.secondary)
                            .frame(width: 110, alignment: .leading)
                        TextField(key.defaultWord(content.language), text: wordBinding(key))
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 17))
                    }
                }
            }
        }
    }

    private func wordBinding(_ key: LabelKey) -> Binding<String> {
        Binding(
            get: { content.words[content.language.rawValue]?[key.rawValue] ?? "" },
            set: { newValue in
                content.words[content.language.rawValue, default: [:]][key.rawValue] = newValue
                content.save()
            }
        )
    }

    // MARK: Pictures

    private var picturesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pictures").font(.title2.bold())
            Text("Click Choose… or drag a picture onto a box. Square pictures fit best.")
                .foregroundStyle(.secondary)
            ForEach(PictureSlot.Group.allCases, id: \.self) { group in
                Text(group.rawValue).font(.headline).padding(.top, 8)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16, alignment: .top)], spacing: 18) {
                    ForEach(PictureSlot.all.filter { $0.group == group }) { slot in
                        PictureTile(slot: slot, version: pictureVersion,
                                    choose: { choosePicture(for: slot) },
                                    drop: { url in importPicture(from: url, for: slot) },
                                    reset: { resetPicture(slot) })
                    }
                }
            }
        }
    }

    private func choosePicture(for slot: PictureSlot) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a picture for “\(slot.title) (\(slot.group.rawValue.lowercased()))”"
        if panel.runModal() == .OK, let url = panel.url {
            importPicture(from: url, for: slot)
        }
    }

    /// Copies the picture into the shared folder, shrunk to at most 1000 pixels a side
    /// (widgets have little memory, and the widget is never bigger than that).
    @discardableResult
    private func importPicture(from url: URL, for slot: PictureSlot) -> Bool {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let image = NSImage(contentsOf: url),
              let data = Self.shrunkJPEG(image),
              let folder = SharedStore.picturesFolder,
              let file = SharedStore.pictureFile(slot.id) else { return false }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard (try? data.write(to: file, options: .atomic)) != nil else { return false }
        pictureVersion += 1
        updateWidget()
        return true
    }

    private func resetPicture(_ slot: PictureSlot) {
        if let file = SharedStore.pictureFile(slot.id) { try? FileManager.default.removeItem(at: file) }
        pictureVersion += 1
        updateWidget()
    }

    private func updateWidget() {
        content.save()
        WidgetCenter.shared.reloadAllTimelines()
        updatedNote = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { updatedNote = false }
    }

    static func shrunkJPEG(_ image: NSImage, maxSide: CGFloat = 1000) -> Data? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let scale = min(1, maxSide / max(w, h))
        let nw = Int((w * scale).rounded()), nh = Int((h * scale).rounded())
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: nw, height: nh, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: nw, height: nh))
        guard let out = ctx.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: out).representation(using: .jpeg, properties: [.compressionFactor: 0.9])
    }
}

/// One picture box: thumbnail, name, and Choose… / Reset buttons.
private struct PictureTile: View {
    let slot: PictureSlot
    let version: Int
    let choose: () -> Void
    let drop: (URL) -> Bool
    let reset: () -> Void
    @State private var dropTargeted = false

    /// The built-in pictures live inside the widget, which is inside this app.
    private static let widgetBundle: Bundle? = Bundle.main.builtInPlugInsURL
        .flatMap { Bundle(url: $0.appendingPathComponent("VaanilaiWidgetExtension.appex")) }

    var body: some View {
        let custom = SharedStore.customPicture(slot.id)
        let picture = custom ?? Self.widgetBundle?.image(forResource: slot.id)
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(.quaternary)
                if let picture {
                    Image(nsImage: picture).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo").font(.largeTitle).foregroundStyle(.secondary)
                }
            }
            .frame(width: 150, height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(dropTargeted ? Color.accentColor : .clear, lineWidth: 3)
            }
            .dropDestination(for: URL.self) { urls, _ in
                urls.first.map(drop) ?? false
            } isTargeted: { dropTargeted = $0 }
            .id(version)

            Text(slot.title).font(.callout).lineLimit(3).frame(width: 150, alignment: .leading)
            Text(custom == nil ? "Built-in picture" : "Your picture")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("Choose…", action: choose)
                if custom != nil { Button("Reset", action: reset) }
            }
            .controlSize(.small)
        }
    }
}

#Preview {
    CustomizeView().frame(width: 760, height: 720)
}
