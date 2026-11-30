import Foundation
import Observation
import UniformTypeIdentifiers
import CoreTransferable
#if os(macOS)
import AppKit
#else
import UIKit
import SwiftUI
import Photos
import PhotosUI
#endif

/// Owns the list of jobs and runs them one after another.
@MainActor @Observable
final class JobQueue {
    static let shared = JobQueue()

    private(set) var jobs: [LevelingJob] = []
    private var isProcessing = false
    private let settings = LevelerSettings.shared

    static let acceptedTypes: [UTType] = [.movie, .video, .mpeg4Movie, .quickTimeMovie, .audio, .wav, .aiff, .mp3, .mpeg4Audio]

    static func accepts(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .audiovisualContent)
    }

    func add(_ urls: [URL]) {
        for url in urls where Self.accepts(url) {
            jobs.append(LevelingJob(sourceURL: url))
        }
        processNext()
    }

    func remove(_ job: LevelingJob) {
        job.cancel()
        jobs.removeAll { $0.id == job.id }
    }

    func clearFinished() {
        jobs.removeAll { !$0.isActive }
    }

    var hasFinished: Bool { jobs.contains { !$0.isActive } }

    private func processNext() {
        guard !isProcessing, let job = jobs.first(where: { $0.state == .waiting }) else { return }
        isProcessing = true
        Task { await run(job); isProcessing = false; processNext() }
    }

    private func run(_ job: LevelingJob) async {
        job.state = .running
        job.startedAt = Date()
        var scopes: [URL] = []
        defer { scopes.forEach { $0.stopAccessingSecurityScopedResource() } }
        #if os(macOS)
        let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Leveling audio")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        #else
        let backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Leveling audio")
        UIApplication.shared.isIdleTimerDisabled = true
        defer {
            UIApplication.shared.isIdleTimerDisabled = false
            UIApplication.shared.endBackgroundTask(backgroundTask)
        }
        #endif

        if job.sourceURL.startAccessingSecurityScopedResource() { scopes.append(job.sourceURL) }
        do {
            guard let destination = await resolveDestination(for: job.sourceURL, scopes: &scopes) else {
                job.state = .cancelled
                return
            }
            let parameters = settings.levelingParameters
            let ceiling = settings.truePeakCeiling
            let forceMono = settings.outputChannels == .mono
            let voiceIsolation: Double? = settings.voiceIsolation ? settings.voiceIsolationAmount : nil
            let mouthDeclick = settings.mouthDeclickParameters
            let breathControl = settings.breathControlParameters
            var sidecar: URL?
            if settings.exportWAVWithVideo && LevelingEngine.isVideo(job.sourceURL) {
                sidecar = Self.uniqueURL(in: destination.deletingLastPathComponent(),
                                         baseName: destination.deletingPathExtension().lastPathComponent, ext: "wav")
            }
            let token = job.cancelToken
            let source = job.sourceURL
            let report = try await Task.detached(priority: .userInitiated) {
                try await LevelingEngine.process(source: source, destination: destination, parameters: parameters,
                                                 truePeakCeiling: ceiling,
                                                 forceMono: forceMono,
                                                 audioSidecar: sidecar,
                                                 voiceIsolation: voiceIsolation,
                                                 mouthDeclick: mouthDeclick,
                                                 breathControl: breathControl,
                                                 progress: { p in
                                                     Task { @MainActor in
                                                         job.phase = p.phase
                                                         job.progress = p.fraction
                                                     }
                                                 },
                                                 isCancelled: { token.isCancelled })
            }.value
            job.report = report
            job.progress = 1
            job.finishedAt = Date()
            job.state = .finished
            #if os(macOS)
            if settings.revealWhenDone {
                NSWorkspace.shared.activateFileViewerSelecting([destination])
            }
            #else
            if settings.saveVideosToPhotos && LevelingEngine.isVideo(destination) {
                job.savedToPhotos = await Self.saveToPhotos(destination)
            }
            #endif
        } catch LevelerError.cancelled {
            job.state = .cancelled
        } catch {
            job.state = .failed(error.localizedDescription)
        }
    }

    // MARK: Destination

    private static func uniqueURL(in folder: URL, baseName: String, ext: String) -> URL {
        var candidate = folder.appendingPathComponent(baseName).appendingPathExtension(ext)
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = folder.appendingPathComponent("\(baseName) \(n)").appendingPathExtension(ext)
            n += 1
        }
        return candidate
    }

    #if os(macOS)
    /// Works out where the output goes, asking the user when the sandbox or settings require it.
    /// Any security scopes started along the way are appended to `scopes` for the caller to end.
    private func resolveDestination(for source: URL, scopes: inout [URL]) async -> URL? {
        let ext = LevelingEngine.outputExtension(for: source)
        let baseName = source.deletingPathExtension().lastPathComponent + " leveled"
        let sourceFolder = source.deletingLastPathComponent()

        switch settings.saveMode {
        case .askEveryTime:
            return await askForFile(named: baseName, ext: ext, in: sourceFolder)

        case .fixedFolder:
            var folder = settings.resolveFixedFolder()
            if folder == nil {
                folder = await askForFolder(startingAt: nil,
                                            message: "Choose the folder where leveled files should be saved.")
                if let folder {
                    settings.setFixedFolder(folder)
                    _ = folder.startAccessingSecurityScopedResource()
                }
            }
            guard let folder else { return nil }
            scopes.append(folder)
            return Self.uniqueURL(in: folder, baseName: baseName, ext: ext)

        case .nextToOriginal:
            if FileManager.default.isWritableFile(atPath: sourceFolder.path) {
                return Self.uniqueURL(in: sourceFolder, baseName: baseName, ext: ext)
            }
            if let granted = settings.grantedFolder(containing: sourceFolder) {
                scopes.append(granted)
                return Self.uniqueURL(in: sourceFolder, baseName: baseName, ext: ext)
            }
            // The sandbox only lets us write where the user has pointed us. Ask once per folder.
            if let folder = await askForFolder(startingAt: sourceFolder,
                                               message: "Leveler needs permission to save next to “\(source.lastPathComponent)”.\nClick Allow to save leveled files into this folder.") {
                settings.rememberGrant(for: folder)
                _ = folder.startAccessingSecurityScopedResource()
                scopes.append(folder)
                let target = sourceFolder.standardizedFileURL.path.hasPrefix(folder.standardizedFileURL.path) ? sourceFolder : folder
                return Self.uniqueURL(in: target, baseName: baseName, ext: ext)
            }
            return await askForFile(named: baseName, ext: ext, in: sourceFolder)
        }
    }

    private func askForFile(named baseName: String, ext: String, in folder: URL) async -> URL? {
        let panel = NSSavePanel()
        panel.title = "Save Leveled File"
        panel.nameFieldStringValue = Self.uniqueURL(in: folder, baseName: baseName, ext: ext).lastPathComponent
        panel.directoryURL = folder
        if let type = UTType(filenameExtension: ext) { panel.allowedContentTypes = [type] }
        panel.canCreateDirectories = true
        let response = await panel.begin()
        guard response == .OK, let url = panel.url else { return nil }
        return url
    }

    private func askForFolder(startingAt folder: URL?, message: String) async -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Allow"
        panel.message = message
        panel.directoryURL = folder
        let response = await panel.begin()
        guard response == .OK, let url = panel.url else { return nil }
        return url
    }

    #else

    /// iPhone and iPad: everything lands in the app's Documents folder, visible in Files.
    private func resolveDestination(for source: URL, scopes: inout [URL]) async -> URL? {
        let ext = LevelingEngine.outputExtension(for: source)
        let baseName = source.deletingPathExtension().lastPathComponent + " leveled"
        return Self.uniqueURL(in: Self.documentsFolder, baseName: baseName, ext: ext)
    }

    static var documentsFolder: URL {
        let url = URL.documentsDirectory
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Adds a leveled video to the Photos library. Returns whether it worked.
    private static func saveToPhotos(_ url: URL) async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            return true
        } catch {
            return false
        }
    }

    // MARK: Photos import

    /// Copies videos picked from the Photos library into a temporary folder and queues them.
    func add(photoItems items: [PhotosPickerItem]) {
        Task {
            var urls: [URL] = []
            for item in items {
                if let movie = try? await item.loadTransferable(type: PickedVideo.self) {
                    urls.append(movie.url)
                }
            }
            add(urls)
        }
    }
    #endif
}

#if os(iOS)
/// "On My iPhone" or "On My iPad", as the Files app labels local storage.
@MainActor var deviceFolderName: String {
    UIDevice.current.userInterfaceIdiom == .pad ? "On My iPad" : "On My iPhone"
}

/// A video received from the Photos picker, copied to a temporary file we own.
struct PickedVideo: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { video in
            SentTransferredFile(video.url)
        } importing: { received in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Imports", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd 'at' h.mm.ss a"
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            var destination = folder.appendingPathComponent("Video \(formatter.string(from: Date()))").appendingPathExtension(ext)
            var n = 2
            while FileManager.default.fileExists(atPath: destination.path) {
                destination = folder.appendingPathComponent("Video \(formatter.string(from: Date())) \(n)").appendingPathExtension(ext)
                n += 1
            }
            try FileManager.default.copyItem(at: received.file, to: destination)
            return PickedVideo(url: destination)
        }
    }
}
#endif
