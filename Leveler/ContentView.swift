import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import PhotosUI
#endif

struct ContentView: View {
    @Environment(JobQueue.self) private var queue
    @State private var isTargeted = false
    @State private var showingImporter = false
    #if os(iOS)
    @State private var showingPhotos = false
    @State private var showingSettings = false
    @State private var photoItems: [PhotosPickerItem] = []
    /// Simulator screenshots: open Settings as soon as the view appears.
    var showSettingsOnLaunch = false
    /// Simulator screenshots: pretend the device is folded this way (`--hinge partiallyOpen`).
    var forcedHingePosture: HingePosture?
    #endif

    var body: some View {
        #if os(macOS)
        content()
            .navigationTitle("Leveler")
        #else
        // On iPhone Duo the layout follows the hinge: one screen when flat, and when the
        // device is partially open the queue sits on one half with Settings on the other,
        // nothing crossing the fold.
        HingeLayout(forcedPosture: forcedHingePosture) { posture in
            NavigationStack {
                content(folded: posture == .partiallyOpen)
                    .navigationTitle("Leveler")
                    .navigationBarTitleDisplayMode(.inline)
            }
        } secondary: {
            NavigationStack {
                SettingsView()
            }
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingSettings = false }
                        }
                    }
            }
        }
        .photosPicker(isPresented: $showingPhotos, selection: $photoItems, matching: .videos)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            queue.add(photoItems: items)
            photoItems = []
        }
        .onOpenURL { url in queue.add([url]) }
        .onChange(of: showSettingsOnLaunch, initial: true) { _, show in
            if show { showingSettings = true }
        }
        #endif
    }

    /// `folded`: on iPhone Duo, Settings already occupies the other half of the display.
    private func content(folded: Bool = false) -> some View {
        Group {
            if queue.jobs.isEmpty {
                emptyState
            } else {
                jobList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .overlay {
            if isTargeted {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    .padding(8)
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            let accepted = urls.filter(JobQueue.accepts)
            queue.add(accepted)
            return !accepted.isEmpty
        } isTargeted: { isTargeted = $0 }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: JobQueue.acceptedTypes, allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { queue.add(urls) }
        }
        .toolbar { toolbarItems(folded: folded) }
    }

    @ToolbarContentBuilder
    private func toolbarItems(folded: Bool) -> some ToolbarContent {
        #if os(macOS)
        ToolbarItem {
            Button { showingImporter = true } label: { Label("Open…", systemImage: "plus") }
                .help("Choose files to level")
        }
        if queue.hasFinished {
            ToolbarItem {
                Button { queue.clearFinished() } label: { Label("Clear Finished", systemImage: "xmark.circle") }
                    .help("Remove finished items from the list")
            }
        }
        #else
        // Folded on iPhone Duo, Settings already fills the other half of the display.
        if !folded {
            ToolbarItem(placement: .topBarLeading) {
                Button { showingSettings = true } label: { Label("Settings", systemImage: "gearshape") }
            }
        }
        if queue.hasFinished {
            ToolbarItem(placement: .topBarTrailing) {
                Button { queue.clearFinished() } label: { Label("Clear Finished", systemImage: "xmark.circle") }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button { showingImporter = true } label: { Label("Choose Files…", systemImage: "folder") }
                Button { showingPhotos = true } label: { Label("Choose from Photos…", systemImage: "photo.on.rectangle") }
            } label: {
                Label("Add", systemImage: "plus")
            }
        }
        #endif
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "waveform.badge.magnifyingglass")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.secondary)
                .symbolRenderingMode(.hierarchical)
            #if os(macOS)
            Text("Drop a video or audio file")
                .font(.title2.weight(.semibold))
            Text("The audio is auto-leveled and saved as a new file ending in “leveled”.\nVideo stays untouched.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Choose Files…") { showingImporter = true }
                .controlSize(.large)
                .padding(.top, 6)
            #else
            Text("Level a video or audio file")
                .font(.title2.weight(.semibold))
            Text("The audio is auto-leveled and saved as a new file ending in “leveled” in the Files app.\nVideo stays untouched.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Button { showingImporter = true } label: { Label("Files", systemImage: "folder") }
                Button { showingPhotos = true } label: { Label("Photos", systemImage: "photo.on.rectangle") }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 6)
            #endif
            Text("MP4 · MOV · WAV · M4A · MP3 · AIFF")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(40)
    }

    private var jobList: some View {
        List {
            ForEach(queue.jobs) { job in
                JobRow(job: job)
                    .contextMenu {
                        #if os(macOS)
                        if job.state == .finished, let url = job.report?.outputURL {
                            Button("Show in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([url] + (job.report?.audioSidecarURL.map { [$0] } ?? []))
                            }
                            Button("Open") { NSWorkspace.shared.open(url) }
                            Divider()
                        }
                        #else
                        if job.state == .finished, let url = job.report?.outputURL {
                            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
                            Divider()
                        }
                        #endif
                        Button(job.isActive ? "Cancel" : "Remove", role: .destructive) { queue.remove(job) }
                    }
            }
        }
        #if os(macOS)
        .listStyle(.inset)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            Text("Drop more files anywhere in this window")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(.bar)
        }
        #else
        .listStyle(.plain)
        .safeAreaInset(edge: .bottom) {
            Text("Leveled files are saved in Files › \(deviceFolderName) › Leveler")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(.bar)
        }
        #endif
    }
}

struct JobRow: View {
    @Environment(JobQueue.self) private var queue
    let job: LevelingJob

    var body: some View {
        HStack(spacing: 12) {
            fileIcon
            VStack(alignment: .leading, spacing: 4) {
                Text(job.fileName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                switch job.state {
                case .running:
                    ProgressView(value: job.progress)
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                    Text(job.statusText).font(.caption).foregroundStyle(.secondary)
                case .failed:
                    Text(job.statusText).font(.caption).foregroundStyle(.red).lineLimit(2)
                case .finished:
                    Text(job.statusText).font(.caption).foregroundStyle(.secondary)
                    if let r = job.report {
                        Text(detail(for: r)).font(.caption2).foregroundStyle(.tertiary)
                    }
                default:
                    Text(job.statusText).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            trailingControl
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var fileIcon: some View {
        #if os(macOS)
        Image(nsImage: NSWorkspace.shared.icon(forFile: job.sourceURL.path))
            .resizable()
            .frame(width: 36, height: 36)
        #else
        Image(systemName: LevelingEngine.isVideo(job.sourceURL) ? "film" : "waveform")
            .font(.title2)
            .foregroundStyle(Color.accentColor)
            .frame(width: 36, height: 36)
        #endif
    }

    private func detail(for r: LevelingReport) -> String {
        var text = String(format: "gain %+.1f to %+.1f dB · limiter %.1f dB · %@",
                          r.minGain, r.maxGain, r.limiterGainReduction, r.outputURL.lastPathComponent)
        if let wav = r.audioSidecarURL { text += " + \(wav.lastPathComponent)" }
        if r.clicksRemoved > 0 { text += " · \(r.clicksRemoved) click\(r.clicksRemoved == 1 ? "" : "s")" }
        if r.breathsReduced > 0 { text += " · \(r.breathsReduced) breath\(r.breathsReduced == 1 ? "" : "s")" }
        if r.isAudition { text += " · audition only" }
        if job.savedToPhotos { text += " · saved to Photos" }
        return text
    }

    @ViewBuilder
    private var trailingControl: some View {
        switch job.state {
        case .finished:
            if let url = job.report?.outputURL {
                #if os(macOS)
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Image(systemName: "magnifyingglass.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.plain)
                .help("Show in Finder")
                #else
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.plain)
                #endif
            }
        case .running, .waiting:
            Button { job.cancel() } label: {
                Image(systemName: "xmark.circle.fill").font(.title3).symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plain)
            .help("Cancel")
        case .failed, .cancelled:
            Button { queue.remove(job) } label: {
                Image(systemName: "trash.circle.fill").font(.title3).symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plain)
            .help("Remove")
        }
    }
}

#Preview {
    ContentView().environment(JobQueue.shared)
}
