import Darwin
import Foundation

/// Something that makes the device less trustworthy than a stock iPhone.
public enum IntegrityFinding: Equatable, Sendable {
    /// iOS has been modified: apps can read outside their sandbox and change other apps.
    case jailbreak
    /// A debugger is attached to the app process.
    case debugger
}

/// Basic jailbreak and debugger detection behind a protocol, so tests use a fake.
///
/// Every check can be bypassed by someone who controls the device (hooking), so the app only
/// warns and never blocks: it is a deterrent, not a guarantee (`docs/app/security`, RESILIENCE).
public protocol IntegrityChecking: Sendable {
    /// What was found, most serious first. Empty on a stock device.
    func findings() -> [IntegrityFinding]
}

public struct DeviceIntegrity: IntegrityChecking {
    /// Files and folders that only exist on a jailbroken device.
    static let jailbreakPaths = [
        "/Applications/Cydia.app",
        "/Applications/Sileo.app",
        "/var/jb",
        "/bin/bash",
        "/usr/sbin/sshd",
        "/etc/apt",
        "/private/var/lib/apt",
    ]

    private let fileExists: @Sendable (String) -> Bool
    private let canWriteOutsideSandbox: @Sendable () -> Bool
    private let isBeingDebugged: @Sendable () -> Bool

    /// The real checks. `checksDebugger` is `false` in debug builds, where Xcode is always attached.
    public init(checksDebugger: Bool = true) {
        #if targetEnvironment(simulator)
            // The simulator sees the Mac's file system, where `/bin/bash` and friends exist.
            let fileExists: @Sendable (String) -> Bool = { _ in false }
            let canWrite: @Sendable () -> Bool = { false }
        #else
            let fileExists: @Sendable (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
            let canWrite: @Sendable () -> Bool = { Self.probeWriteOutsideSandbox() }
        #endif
        let isDebugged: @Sendable () -> Bool
        if checksDebugger {
            isDebugged = { Self.isProcessTraced() }
        } else {
            isDebugged = { false }
        }
        self.init(fileExists: fileExists, canWriteOutsideSandbox: canWrite, isBeingDebugged: isDebugged)
    }

    init(
        fileExists: @escaping @Sendable (String) -> Bool,
        canWriteOutsideSandbox: @escaping @Sendable () -> Bool,
        isBeingDebugged: @escaping @Sendable () -> Bool
    ) {
        self.fileExists = fileExists
        self.canWriteOutsideSandbox = canWriteOutsideSandbox
        self.isBeingDebugged = isBeingDebugged
    }

    public func findings() -> [IntegrityFinding] {
        var found: [IntegrityFinding] = []
        if Self.jailbreakPaths.contains(where: fileExists) || canWriteOutsideSandbox() {
            found.append(.jailbreak)
        }
        if isBeingDebugged() {
            found.append(.debugger)
        }
        return found
    }

    /// A sandboxed app cannot write to `/private`; on a jailbroken device it often can.
    private static func probeWriteOutsideSandbox() -> Bool {
        let path = "/private/coinflip-integrity-\(UUID().uuidString)"
        do {
            try Data().write(to: URL(fileURLWithPath: path))
            try? FileManager.default.removeItem(atPath: path)
            return true
        } catch {
            return false
        }
    }

    /// Asks the kernel whether this process carries the "being traced" flag set by debuggers.
    private static func isProcessTraced() -> Bool {
        var info = kinfo_proc()
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var size = MemoryLayout<kinfo_proc>.stride
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }
}
