import CraCore
import Testing

struct DataFolderOwnerTests {
    private let alive: Set<Int32> = [500, 777]

    /// A test copy with a data folder of its own owns it while the installed Cra runs (GitHub #299's scenario).
    @Test(.bug("https://github.com/VictorKildahl/cra/issues/299"))
    func aFolderNoOneLocksIsFree() {
        #expect(DataFolderOwner.isFree(lockTarget: nil, host: "mac", me: 777) { alive.contains($0) })
    }

    @Test func anotherLiveCraOnTheFolderHoldsIt() {
        #expect(!DataFolderOwner.isFree(lockTarget: "mac-500", host: "mac", me: 777) { alive.contains($0) })
    }

    @Test func aStaleLockOrOursIsFree() {
        #expect(DataFolderOwner.isFree(lockTarget: "mac-321", host: "mac", me: 777) { alive.contains($0) })
        #expect(DataFolderOwner.isFree(lockTarget: "mac-777", host: "mac", me: 777) { alive.contains($0) })
    }

    @Test func aHostNameWithDashesStillParses() {
        #expect(!DataFolderOwner.isFree(lockTarget: "victors-mac-book-500", host: "victors-mac-book", me: 777) { alive.contains($0) })
        #expect(DataFolderOwner.isFree(lockTarget: "victors-mac-book-321", host: "victors-mac-book", me: 777) { alive.contains($0) })
    }

    /// Chrome's framework reports a launch it handed to the running Cra as a plain 0 (ChromeMain folds
    /// PROCESS_NOTIFIED into a normal exit), so a link that macOS opened in a second copy of Cra showed
    /// "Cra could not start Chromium" while the running Cra opened it in a Little Window.
    @Test func aLaunchTheRunningCraTookQuitsQuietly() {
        #expect(DataFolderOwner.launchWentToOwner(engineNotified: false, folderWasFree: false, anotherCraRuns: true))
        #expect(DataFolderOwner.launchWentToOwner(engineNotified: true, folderWasFree: true, anotherCraRuns: false))
        // Chrome on the Mac takes over a lock from another host or a dead Cra and starts, so these are real failures.
        #expect(!DataFolderOwner.launchWentToOwner(engineNotified: false, folderWasFree: true, anotherCraRuns: true))
        #expect(!DataFolderOwner.launchWentToOwner(engineNotified: false, folderWasFree: false, anotherCraRuns: false))
    }

    @Test func anotherHostOrAnUnreadableLockCountsAsHeld() {
        #expect(!DataFolderOwner.isFree(lockTarget: "other-321", host: "mac", me: 777) { alive.contains($0) })
        #expect(!DataFolderOwner.isFree(lockTarget: "garbage", host: "mac", me: 777) { alive.contains($0) })
    }
}
