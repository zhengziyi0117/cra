import AppKit

/// Notify Me as the app runs it: the real page loader, model, notifications and store behind `PageWatchService` and
/// `PageWatchNotifier`, which the harness (scripts/test-page-watch.sh) builds with its own.
extension PageWatchService {
    static let shared = PageWatchService(
        clock: LiveScheduler.shared,
        load: { url, profilePath in await PageWatchPage.load(url: url, profilePath: profilePath) },
        model: TidyTabsService.fakeModel ? .fixture : .maxProvider,
        notify: { watch, answer in PageWatchNotifier.shared.deliver(watch, answer: answer) },
        tellBroken: { watch, content in PageWatchNotifier.shared.tellBroken(watch, content: content) },
        watchAdded: { PageWatchNotifier.shared.requestPermissionIfNeeded() },
        // The cached status is what views observe; the fresh one catches Apple Intelligence turned off since.
        modelAvailable: { TidyTabsService.shared.modelAvailable && TidyTabsService.shared.currentModelAvailable },
        enabled: { (NSApp.delegate as? AppDelegate)?.store.settings.notifyMe == true },
        profilePath: { (NSApp.delegate as? AppDelegate)?.store.profilePath(profile: $0) })
}

/// Notify Me on the chosen Max provider, asked at each call: ChatGPT gets the same fitted request and answers in JSON;
/// otherwise it is the Mac's own model (`PageWatchModel.calls`).
@MainActor
extension PageWatchModelCalls {
    static var maxProvider: PageWatchModelCalls {
        let mac = PageWatchModel.calls
        return PageWatchModelCalls(
            condition: { await ask($0, #"{"number":"what the number is, such as price, or empty","direction":"fallsBelow, risesAbove, goesDown, goesUp or none","amount":"the amount the sentence names, copied as written, or empty","isReduction":false}; isReduction is true only when the number is a discount or saving"#,
                                   mac.condition) { (a: CloudCondition) in a.reply } },
            question: { await ask($0, #"{"question":"the sentence as one short yes-or-no question"}"#, mac.question) { (a: CloudQuestion) in a.question } },
            amounts: { await ask($0, #"{"before":"the number in the removed lines, copied exactly, or empty","after":"the number in the added lines, copied exactly, or empty"}"#,
                                 mac.amounts) { (a: CloudAmounts) in PageWatchAmountsReply(before: a.before, after: a.after) } },
            evidence: { await ask($0, #"{"line":0}; the number of the one line that best answers yes, or 0 when none does"#,
                                  mac.evidence) { (a: CloudEvidence) in a.line } },
            line: { await ask($0, cloudLineShape, mac.line) { (a: CloudLine) in a.reply } },
            lines: { await ask($0, cloudLineShape, mac.lines) { (a: CloudLine) in a.reply } },
            anyChange: { await ask($0, #"{"summary":"one short sentence saying what changed","matches":true}"#,
                                   mac.anyChange) { (a: CloudChange) in PageWatchAnswer(matches: a.matches, summary: a.summary) } },
            countTokens: { try await count($0, $1, $2, mac: mac.countTokens) }, estimatedTokenCount: mac.estimatedTokenCount)
    }

    private static let cloudLineShape = #"{"answer":"yes, no or doesNotSay"}"#
    private struct CloudCondition: Decodable {
        enum Direction: String, Decodable { case fallsBelow, risesAbove, goesDown, goesUp, none }
        let number: String, direction: Direction, amount: String, isReduction: Bool
        var reply: PageWatchConditionReply {
            let to: PageWatchConditionReply.Direction = switch direction {
            case .fallsBelow: .fallsBelow
            case .risesAbove: .risesAbove
            case .goesDown: .goesDown
            case .goesUp: .goesUp
            case .none: .none
            }
            return PageWatchConditionReply(number: number, direction: to, amount: amount, isReduction: isReduction)
        }
    }
    private struct CloudQuestion: Decodable { let question: String }
    private struct CloudAmounts: Decodable { let before: String, after: String }
    private struct CloudEvidence: Decodable { let line: Int }
    private struct CloudLine: Decodable {
        enum Answer: String, Decodable { case yes, no, doesNotSay }
        let answer: Answer
        var reply: PageWatchLineAnswer {
            switch answer {
            case .yes: .yes
            case .no: .no
            case .doesNotSay: .doesNotSay
            }
        }
    }
    private struct CloudChange: Decodable { let summary: String, matches: Bool }

    private static func ask<Answer: Decodable, Value>(_ request: PageWatchModelRequest, _ shape: String, _ mac: Call<Value>,
                                                      _ value: (Answer) -> Value) async -> PageWatchReply<Value> {
        guard ChatGPTMax.shared.selected else { return await mac(request) }
        do {
            let answer: Answer = try await ChatGPTMax.shared.answer(request.fitted.instructions, prompt: request.fitted.prompt, shape: shape)
            return .answer(value(answer))
        } catch {
            if !(error is CancellationError) { CraLog.note("Notify Me: ChatGPT failed at \(request.stage.rawValue)") }
            return .failed
        }
    }

    /// The Mac's tokenizer needs its model, so a request for ChatGPT is measured in bytes, never fewer than tokens.
    private static func count(_ stage: PageWatchPrompt.Stage, _ instructions: String, _ prompt: String,
                              mac: PageWatchPrompt.TokenCount?) async throws -> Int {
        if !ChatGPTMax.shared.selected, let mac { return try await mac(stage, instructions, prompt) }
        return instructions.utf8.count + prompt.utf8.count
    }
}

extension PageWatchNotifier {
    fileprivate static let system = SystemPageWatchNotificationCenter.make()

    /// `cra://debug?notifications=`: the center Notify Me and Chromium's page banners share (#1310).
    static func debugSystemCenter() async -> String { await system?.debugState() ?? "no center (no app bundle)" }

    static let shared = PageWatchNotifier(center: system) { watch, content in
        (NSApp.delegate as? AppDelegate)?.showPageWatchMatch(watch, content: content)
    }
}

extension AppDelegate {
    /// At launch: the notification delegate before launch ends (a click that started Cra arrives through it), then
    /// the checks. Nothing is asked of the person here.
    func startNotifyMe() {
        let notifier = PageWatchNotifier.shared
        if let system = PageWatchNotifier.system {
            system.appIsActive = { NSApp.isActive }
            system.opened = { [weak self] info in
                guard let target = PageWatchNotifier.target(of: info) else { return }
                self?.openWatchedPage(target.url, profileID: target.profileID)
            }
        }
        notifier.refreshPermission()
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { PageWatchNotifier.shared.refreshPermission() }
        }
        store.notifyMeChanged = { on in
            if on { PageWatchService.shared.tick() } else { PageWatchService.shared.cancelAll() }
        }
        PageWatchService.shared.start()
    }

    /// A match while Cra runs: the unread dot on the page's sidebar row, and with Cra in front a toast, which a click
    /// turns into the page.
    func showPageWatchMatch(_ watch: PageWatch, content: PageWatchNotification.Content) {
        if let tab = sidebarTab(showing: watch) { store.markUnread(tab) }
        guard NSApp.isActive, let main, main.window?.isVisible == true else { return }
        main.showToast("\(content.title): \(content.body)") { [weak self] in
            self?.openWatchedPage(watch.url, profileID: watch.profileID)
        }
    }

    /// A Notify Me notification's click: the tab already showing the page in that profile comes to the front, else
    /// the page opens in a space of that profile (the one in front when it is one), as a link from another app opens
    /// in the space Air Traffic Control names. With no such space left, one is made for the profile
    /// (`PageWatchOpening`): the page never opens with another profile's cookies.
    func openWatchedPage(_ url: String, profileID: UUID?) {
        let watch = PageWatch(url: url, title: "", profileID: profileID, createdAt: store.clock.now)
        if let tab = sidebarTab(showing: watch), let space = store.spaceID(ofItem: tab) {
            let target = useNormalWindow(forSpace: space)
            store.selectTab(tab, in: space, window: target.windowID)
        } else {
            let profile = store.profile(profileID)
            let front = store.focusedSpaceID(window: useNormalWindow().windowID)
            let spaces = store.orderedSpaces.map {
                PageWatchOpening.Space(id: $0.id, profileID: store.profileID(space: $0.id), incognito: store.isIncognito(space: $0.id))
            }
            let space: UUID
            if let fitting = PageWatchOpening.space(profileID: profile?.id, front: front, spaces: spaces) {
                space = fitting
            } else {
                space = store.createSpace(title: profile?.name ?? "Default", emoji: "", focus: false).id
                store.setProfile(profile?.id, forSpace: space)
                CraLog.note("Notify Me: made a space for a watched page's profile")
            }
            let target = useNormalWindow(forSpace: space)
            store.createTab(url: url, in: space, select: true, window: target.windowID)
        }
        main.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// The sidebar tab on `watch`'s page in its profile, outside incognito windows.
    private func sidebarTab(showing watch: PageWatch) -> UUID? {
        let profile = store.profile(watch.profileID)?.id
        return store.allTabs().first { item in
            guard let url = item.tab?.url, watch.isPage(url), !store.isIncognito(space: store.spaceID(ofItem: item.id)) else { return false }
            return store.profileID(item: item.id) == profile
        }?.id
    }
}
