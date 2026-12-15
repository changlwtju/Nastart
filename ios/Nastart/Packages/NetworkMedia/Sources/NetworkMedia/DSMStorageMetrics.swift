import Foundation

/// Normalized raw volume entry parsed from Synology DSM storage or utilization APIs.
public struct DSMStorageVolumeSample: Equatable, Sendable {
    public let id: String?
    public let name: String?
    public let status: String?
    public let totalBytes: Double
    public let usedBytes: Double

    public init(
        id: String? = nil,
        name: String? = nil,
        status: String? = nil,
        totalBytes: Double,
        usedBytes: Double
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
    }
}

/// Consistent primary-volume storage metrics shared across iOS, iPadOS, and tvOS.
public struct DSMStorageSummary: Equatable, Sendable {
    public let totalBytes: Double
    public let usedBytes: Double
    public let freeBytes: Double
    /// Normalized 0...1 ratio for `NASDevice.storageUsed` and `TaskAutoInput.storageUsedRatio`.
    public let usedRatio: Double
    /// Percentage 0...100 for display formats expecting percentage points.
    public let usedPercentage: Double

    public init(totalBytes: Double, usedBytes: Double) {
        let safeTotal = totalBytes.isFinite && totalBytes > 0 ? totalBytes : 0
        let safeUsed = usedBytes.isFinite ? min(max(usedBytes, 0), safeTotal) : 0
        self.totalBytes = safeTotal
        self.usedBytes = safeUsed
        self.freeBytes = max(safeTotal - safeUsed, 0)
        self.usedRatio = safeTotal > 0 ? min(max(safeUsed / safeTotal, 0), 1) : 0
        self.usedPercentage = self.usedRatio * 100
    }
}

public enum DSMStorageMetrics {
    /// Selects the primary NAS data volume (e.g. `volume_1` / `/volume1`) so secondary backup
    /// volumes or caches do not distort the primary volume percentage across devices.
    /// Unnamed fixtures with no explicit volume identifiers continue summing valid rows.
    public static func selectPrimarySummary(from samples: [DSMStorageVolumeSample]) -> DSMStorageSummary? {
        let valid = samples.filter { sample in
            sample.totalBytes.isFinite
                && sample.totalBytes > 0
                && sample.usedBytes.isFinite
                && sample.usedBytes >= 0
                && sample.usedBytes <= sample.totalBytes
                && !isExcludedVolume(sample)
        }
        guard !valid.isEmpty else { return nil }

        let indexed = valid.compactMap { sample -> (index: Int, sample: DSMStorageVolumeSample)? in
            guard let index = synologyVolumeIndex(id: sample.id, name: sample.name) else {
                return nil
            }
            return (index, sample)
        }
        if let primary = indexed.min(by: { lhs, rhs in
            if lhs.index != rhs.index { return lhs.index < rhs.index }
            return lhs.sample.totalBytes > rhs.sample.totalBytes
        }) {
            return DSMStorageSummary(totalBytes: primary.sample.totalBytes, usedBytes: primary.sample.usedBytes)
        }

        let totalBytes = valid.reduce(0) { $0 + $1.totalBytes }
        let usedBytes = valid.reduce(0) { $0 + $1.usedBytes }
        guard totalBytes.isFinite, usedBytes.isFinite, totalBytes > 0 else { return nil }
        return DSMStorageSummary(totalBytes: totalBytes, usedBytes: usedBytes)
    }

    /// Converts a percentage (`0...100`) or already-normalized ratio cleanly if needed, while
    /// preserving explicit API boundaries (`0...1` ratio vs `0...100` percentage).
    public static func ratioFromPercentage(_ percentage: Double?) -> Double? {
        guard let percentage, percentage.isFinite, percentage >= 0 else { return nil }
        return min(max(percentage / 100, 0), 1)
    }

    private static func isExcludedVolume(_ sample: DSMStorageVolumeSample) -> Bool {
        if let status = sample.status?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           status == "crashed" {
            return true
        }
        let tokens = [sample.id, sample.name]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        for token in tokens {
            if token.contains("cache")
                || token.contains("hotspare")
                || token.hasPrefix("usb")
                || token.contains("/volumeusb")
                || token.hasPrefix("esata")
                || token.contains("/volumeesata") {
                return true
            }
        }
        return false
    }

    static func synologyVolumeIndex(id: String?, name: String?) -> Int? {
        for raw in [id, name] {
            guard let raw else { continue }
            let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if normalized.isEmpty { continue }
            for pattern in [
                #"^volume[_\s-]*([0-9]+)$"#,
                #"^/volume([0-9]+)(?:/.*)?$"#
            ] {
                if let regex = try? NSRegularExpression(pattern: pattern),
                   let match = regex.firstMatch(in: normalized, range: NSRange(normalized.startIndex..., in: normalized)),
                   let range = Range(match.range(at: 1), in: normalized),
                   let number = Int(normalized[range]),
                   number > 0 {
                    return number
                }
            }
        }
        return nil
    }
}
