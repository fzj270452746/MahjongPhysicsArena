//
//  ProgressStore.swift
//  MahjongPhysicsArena
//
//  Persists level completion and star ratings in UserDefaults so progress
//  survives relaunch and levels unlock in sequence.
//

import Foundation

final class ProgressStore {

    static let shared = ProgressStore()
    private init() { load() }

    private let key = "mpa.progress.v1"

    /// Stars earned per level index (0 = locked/unplayed, 1...3 = cleared).
    private(set) var stars: [Int: Int] = [:]

    /// Highest unlocked level index. Level 0 is always unlocked.
    var highestUnlocked: Int {
        let cleared = stars.filter { $0.value > 0 }.keys.max() ?? -1
        return cleared + 1
    }

    func isUnlocked(_ index: Int) -> Bool {
        index <= highestUnlocked
    }

    func stars(for index: Int) -> Int { stars[index] ?? 0 }

    /// Records a clear. Keeps the best star count seen for that level.
    func recordClear(index: Int, stars newStars: Int) {
        let best = max(stars[index] ?? 0, newStars)
        stars[index] = best
        save()
    }

    var totalStars: Int { stars.values.reduce(0, +) }

    func reset() {
        stars = [:]
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let raw = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] else { return }
        var dict: [Int: Int] = [:]
        for (k, v) in raw {
            if let i = Int(k) { dict[i] = v }
        }
        stars = dict
    }

    private func save() {
        var raw: [String: Int] = [:]
        for (k, v) in stars { raw[String(k)] = v }
        UserDefaults.standard.set(raw, forKey: key)
    }
}
