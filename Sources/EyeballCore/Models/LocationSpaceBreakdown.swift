// SPDX-License-Identifier: MIT

import Foundation

/// Heuristic storage categories inspired by System Settings → Storage.
/// Sizes are approximate path-based estimates, not Apple’s private classification.
public enum LocationSpaceSegmentKind: String, Sendable, CaseIterable {
    case documents
    case applications
    case developer
    case mail
    case systemData
    case macos
    case pending
    case free

    public var title: String {
        switch self {
        case .documents: return "Documents"
        case .applications: return "Applications"
        case .developer: return "Developer"
        case .mail: return "Mail"
        case .systemData: return "System Data"
        case .macos: return "macOS"
        case .pending: return "Measuring…"
        case .free: return "Free"
        }
    }

    public var isTappable: Bool {
        switch self {
        case .documents, .applications, .developer, .mail: return true
        case .systemData, .macos, .pending, .free: return false
        }
    }

    /// Primary path to scan when the segment is tapped.
    public func scanTarget(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> ScanTarget? {
        switch self {
        case .documents:
            return ScanTarget(name: "Home", path: homeDirectory.path, kind: .home)
        case .applications:
            let path = "/Applications"
            guard FileManager.default.fileExists(atPath: path) else { return nil }
            return ScanTarget(name: "Applications", path: path, kind: .custom)
        case .developer:
            let path = homeDirectory.appendingPathComponent("Library/Developer", isDirectory: true).path
            guard FileManager.default.fileExists(atPath: path) else { return nil }
            return ScanTarget(name: "Developer", path: path, kind: .custom)
        case .mail:
            let path = homeDirectory.appendingPathComponent("Library/Mail", isDirectory: true).path
            guard FileManager.default.fileExists(atPath: path) else { return nil }
            return ScanTarget(name: "Mail", path: path, kind: .custom)
        case .systemData, .macos, .pending, .free:
            return nil
        }
    }
}

public struct LocationSpaceSegment: Sendable, Equatable, Identifiable {
    public var id: LocationSpaceSegmentKind { kind }
    public let kind: LocationSpaceSegmentKind
    public let bytes: Int64

    public init(kind: LocationSpaceSegmentKind, bytes: Int64) {
        self.kind = kind
        self.bytes = max(0, bytes)
    }
}

/// Breakdown of boot-volume space for the location picker glimpse bar.
public struct LocationSpaceBreakdown: Sendable, Equatable {
    public let capacity: VolumeCapacity
    public let documentsBytes: Int64?
    public let applicationsBytes: Int64?
    public let developerBytes: Int64?
    public let mailBytes: Int64?
    public let macosBytes: Int64?

    public init(
        capacity: VolumeCapacity,
        documentsBytes: Int64? = nil,
        applicationsBytes: Int64? = nil,
        developerBytes: Int64? = nil,
        mailBytes: Int64? = nil,
        macosBytes: Int64? = nil
    ) {
        self.capacity = capacity
        self.documentsBytes = documentsBytes.map { max(0, $0) }
        self.applicationsBytes = applicationsBytes.map { max(0, $0) }
        self.developerBytes = developerBytes.map { max(0, $0) }
        self.mailBytes = mailBytes.map { max(0, $0) }
        self.macosBytes = macosBytes.map { max(0, $0) }
    }

    public var isComplete: Bool {
        documentsBytes != nil
            && applicationsBytes != nil
            && developerBytes != nil
            && mailBytes != nil
            && macosBytes != nil
    }

    public var knownCategoryBytes: Int64 {
        let documents = documentsBytes ?? 0
        let applications = applicationsBytes ?? 0
        let developer = developerBytes ?? 0
        let mail = mailBytes ?? 0
        let macos = macosBytes ?? 0
        return documents + applications + developer + mail + macos
    }

    public var systemDataBytes: Int64? {
        guard isComplete else { return nil }
        return max(0, capacity.usedBytes - knownCategoryBytes)
    }

    public var pendingBytes: Int64 {
        guard !isComplete else { return 0 }
        return max(0, capacity.usedBytes - knownCategoryBytes)
    }

    /// Non-zero slices for the stacked bar, in display order.
    public var barSegments: [LocationSpaceSegment] {
        let used = capacity.usedBytes
        let free = capacity.availableBytes
        var weights: [(LocationSpaceSegmentKind, Int64)] = [
            (.documents, documentsBytes ?? 0),
            (.applications, applicationsBytes ?? 0),
            (.developer, developerBytes ?? 0),
            (.mail, mailBytes ?? 0),
        ]
        if isComplete {
            weights.append((.systemData, systemDataBytes ?? 0))
            weights.append((.macos, macosBytes ?? 0))
        } else {
            weights.append((.pending, pendingBytes))
        }
        weights = weights.filter { $0.1 > 0 }

        let weightTotal = weights.reduce(Int64(0)) { $0 + $1.1 }
        var usedSlices: [(LocationSpaceSegmentKind, Int64)] = []
        if used > 0, weightTotal > 0 {
            if weightTotal <= used {
                usedSlices = weights
            } else {
                for (kind, weight) in weights {
                    let scaled = (weight * used) / weightTotal
                    if scaled > 0 { usedSlices.append((kind, scaled)) }
                }
            }
        }

        var segments = usedSlices.map { LocationSpaceSegment(kind: $0.0, bytes: $0.1) }
        if free > 0 {
            segments.append(LocationSpaceSegment(kind: .free, bytes: free))
        }
        return segments
    }

    /// Legend rows matching System Settings style (categories only; free is shown in the bar).
    public var legendSegments: [LocationSpaceSegment] {
        var segments: [LocationSpaceSegment] = []
        if let documentsBytes {
            segments.append(LocationSpaceSegment(kind: .documents, bytes: documentsBytes))
        }
        if let applicationsBytes {
            segments.append(LocationSpaceSegment(kind: .applications, bytes: applicationsBytes))
        }
        if let developerBytes {
            segments.append(LocationSpaceSegment(kind: .developer, bytes: developerBytes))
        }
        if let mailBytes {
            segments.append(LocationSpaceSegment(kind: .mail, bytes: mailBytes))
        }
        if isComplete {
            if let systemDataBytes {
                segments.append(LocationSpaceSegment(kind: .systemData, bytes: systemDataBytes))
            }
            if let macosBytes, macosBytes > 0 {
                segments.append(LocationSpaceSegment(kind: .macos, bytes: macosBytes))
            }
        } else if pendingBytes > 0 {
            segments.append(LocationSpaceSegment(kind: .pending, bytes: pendingBytes))
        }
        return segments
    }

    public func updating(documents bytes: Int64) -> LocationSpaceBreakdown {
        mutating(documentsBytes: bytes)
    }

    public func updating(applications bytes: Int64) -> LocationSpaceBreakdown {
        mutating(applicationsBytes: bytes)
    }

    public func updating(developer bytes: Int64) -> LocationSpaceBreakdown {
        mutating(developerBytes: bytes)
    }

    public func updating(mail bytes: Int64) -> LocationSpaceBreakdown {
        mutating(mailBytes: bytes)
    }

    public func updating(macos bytes: Int64) -> LocationSpaceBreakdown {
        mutating(macosBytes: bytes)
    }

    private func mutating(
        documentsBytes: Int64? = nil,
        applicationsBytes: Int64? = nil,
        developerBytes: Int64? = nil,
        mailBytes: Int64? = nil,
        macosBytes: Int64? = nil
    ) -> LocationSpaceBreakdown {
        LocationSpaceBreakdown(
            capacity: capacity,
            documentsBytes: documentsBytes ?? self.documentsBytes,
            applicationsBytes: applicationsBytes ?? self.applicationsBytes,
            developerBytes: developerBytes ?? self.developerBytes,
            mailBytes: mailBytes ?? self.mailBytes,
            macosBytes: macosBytes ?? self.macosBytes
        )
    }
}
