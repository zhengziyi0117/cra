import Foundation

/// Whether this Cra owns its data folder: no other live process holds Chromium's profile lock in it
/// (`SingletonLock`, a symbolic link to "<host>-<pid>" that Chrome's process singleton makes). Another Cra with a
/// data folder of its own (a test copy with CRA_DATA_DIR, while the installed Cra runs) doesn't count: launch
/// migrations of this folder (extension copies, staged imports, removed profiles) need only the folder to be free
/// (GitHub #299's unpacked-extension-copy failed locally because any running Cra counted).
public enum DataFolderOwner {
    /// `lockTarget`: where `SingletonLock` points, nil without one. `host`: this Mac's host name. `isAlive`: whether
    /// a process id runs. A lock from another host, or one this can't read, counts as held.
    public static func isFree(lockTarget: String?, host: String, me: Int32, isAlive: (Int32) -> Bool) -> Bool {
        guard let target = lockTarget else { return true }
        guard let dash = target.lastIndex(of: "-"), let pid = Int32(target[target.index(after: dash)...]), pid > 0 else {
            return false
        }
        let lockHost = String(target[..<dash])
        guard lockHost == host else { return false }
        return pid == me || !isAlive(pid)
    }

    /// Whether a launch whose Chromium never came up went to the Cra already running, so it quits quietly instead
    /// of reporting a failed start. CEF says so (`engineNotified`). Chrome's framework can't: ChromeMain folds
    /// PROCESS_NOTIFIED into a plain 0, like any normal exit. There a Cra that held the folder at launch and still runs
    /// is the sign: on the Mac, Chrome takes over a lock from another host or a dead process and starts.
    public static func launchWentToOwner(engineNotified: Bool, folderWasFree: Bool, anotherCraRuns: Bool) -> Bool {
        engineNotified || (!folderWasFree && anotherCraRuns)
    }
}
