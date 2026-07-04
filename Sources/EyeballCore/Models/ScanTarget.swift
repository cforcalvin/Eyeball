import Foundation

public enum ScanTargetKind: String, Sendable {
    case home
    case desktop
    case documents
    case downloads
    case volume
    case custom
}

public struct ScanTarget: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let path: String
    public let kind: ScanTargetKind

    public init(id: UUID = UUID(), name: String, path: String, kind: ScanTargetKind) {
        self.id = id
        self.name = name
        self.path = path
        self.kind = kind
    }
}
