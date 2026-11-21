import Foundation

/// An app version as up to three numbers (`3`, `3.4`, `3.4.1`). Missing parts are zero.
public struct FlowVersion: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(_ major: Int, _ minor: Int = 0, _ patch: Int = 0) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    /// Reads `CFBundleShortVersionString`-style text. Anything after the third number, and any
    /// non-numeric suffix on a part (`1.2.0-beta`), is ignored. Nil when there is no leading number.
    public init?(_ string: String) {
        let parts = string.split(separator: ".", omittingEmptySubsequences: false).prefix(3).map { part in
            Int(part.prefix { $0.isNumber })
        }
        guard let first = parts.first, let major = first else { return nil }
        self.major = major
        self.minor = parts.count > 1 ? (parts[1] ?? 0) : 0
        self.patch = parts.count > 2 ? (parts[2] ?? 0) : 0
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    /// True when both name the same major and minor release.
    public func isSameMinor(as other: FlowVersion) -> Bool {
        major == other.major && minor == other.minor
    }

    public static func < (lhs: FlowVersion, rhs: FlowVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }
}
