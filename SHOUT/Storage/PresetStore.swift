//
//  PresetStore.swift
//  SHOUT
//
//  Persists presets as JSON in ~/Library/Application Support/SHOUT/presets.json.
//  Seeds default presets on first launch.
//

import Foundation
import Observation
import OSLog
internal import SwiftUI

private let psLogger = Logger(subsystem: "goffac.SHOUT", category: "PresetStore")

@MainActor
@Observable
final class PresetStore {

    private(set) var presets: [Preset] = []

    private let fileURL: URL = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = support.appendingPathComponent("SHOUT", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("presets.json")
    }()

    init() {
        load()
    }

    // MARK: - CRUD

    func add(_ preset: Preset) {
        var p = preset
        p.sortOrder = (presets.map(\.sortOrder).max() ?? -1) + 1
        presets.append(p)
        save()
    }

    func delete(_ preset: Preset) {
        presets.removeAll { $0.id == preset.id }
        save()
    }

    func move(from source: IndexSet, to destination: Int) {
        presets.move(fromOffsets: source, toOffset: destination)
        // Re-assign sortOrder after move
        for (i, _) in presets.enumerated() {
            presets[i].sortOrder = i
        }
        save()
    }

    func update(_ preset: Preset) {
        if let idx = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[idx] = preset
            save()
        }
    }

    // MARK: - Persistence

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            psLogger.info("No presets file found — seeding defaults")
            presets = Preset.defaultPresets
            save()
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            presets = try JSONDecoder().decode([Preset].self, from: data)
                .sorted { $0.sortOrder < $1.sortOrder }
            psLogger.info("Loaded \(self.presets.count) presets")
        } catch {
            psLogger.error("Failed to load presets: \(error) — using defaults")
            presets = Preset.defaultPresets
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(presets)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            psLogger.error("Failed to save presets: \(error)")
        }
    }
}
