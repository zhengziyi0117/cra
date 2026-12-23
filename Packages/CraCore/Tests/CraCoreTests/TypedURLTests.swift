import CraCore
import Testing

struct TypedURLTests {
    @Test(.bug("https://github.com/VictorKildahl/cra/issues/1191"), arguments: [
        ("example.com:8443", "http://example.com:8443"),
        ("localtest.me:8765/path", "http://localtest.me:8765/path"),
        ("router.local:8080", "http://router.local:8080"),
        ("example.com:8443?q=1", "http://example.com:8443?q=1"),
        ("localhost:3000", "http://localhost:3000"),
        ("192.168.1.1:8080", "http://192.168.1.1:8080"),
        ("mailto:a@b.c", "mailto:a@b.c"),
        ("tel:123", "tel:123"),
        ("javascript:alert(1)", "javascript:alert(1)"),
        ("about:blank", "about:blank"),
        ("data:text/html,hi", "data:text/html,hi"),
        ("cra://settings", "chrome://settings"),
    ])
    func dottedHostsWithPortsOpenOverHTTP(input: String, url: String) {
        #expect(TypedURL.fromInput(input) == url)
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/1191"))
    func dottedHostsWithPortsReachTypedDestinations() {
        #expect(TypedURL.pinnedDestination("example.com:8443/admin") == "http://example.com:8443/admin")
        #expect(TypedURL.navigation(typed: "router.local:8080", rowURL: nil, rowIsForTyped: false) == "http://router.local:8080")
        #expect(MobileSuggestions.destination(forTyped: "example.com:8443", engine: .google) == "http://example.com:8443")
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/1191"))
    func dottedHostsWithPortsAndQueriesReachTypedDestinations() {
        for input in ["example.com:8443?q=1", "example.com:8443#frag", "router.local:8080?a=b#c"] {
            #expect(TypedURL.looksLikeURL(input))
        }
        #expect(TypedURL.navigation(typed: "example.com:8443?q=1", rowURL: nil, rowIsForTyped: false) == "http://example.com:8443?q=1")
        #expect(TypedURL.pinnedDestination("example.com:8443#frag") == "http://example.com:8443#frag")
        #expect(MobileSuggestions.destination(forTyped: "example.com:8443?q=1", engine: .google) == "http://example.com:8443?q=1")
        for input in ["3.14:80?x", "example.com:8443?q=1 x", "example.com:?q", "cra browser", "mailto:a@b.c", "tel:123"] {
            #expect(!TypedURL.looksLikeURL(input))
        }
        #expect(TypedURL.fromInput("mailto:a@b.c") == "mailto:a@b.c")
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/900"))
    func homePathsExpandAndOtherTextKeepsItsRule() {
        #expect(TypedURL.fromInput("~/Desktop/a b.html", home: "/Users/me") == "file:///Users/me/Desktop/a%20b.html")
        #expect(TypedURL.fromInput("~", home: "/Users/me") == "file:///Users/me")
        for input in ["~foo", "~ 50", "cra browser"] {
            #expect(!TypedURL.looksLikeURL(input))
        }
        for input in ["/Users/me/a.html", "/"] {
            #expect(!TypedURL.looksLikeURL(input, filePaths: false))
        }
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/900"))
    func filePathsAreAddresses() {
        for input in ["/Users/me/notes/README.html", "/Users/me/My Notes/a b.html", "~/Desktop/a.html", "~", "/", "/r/swift"] {
            #expect(TypedURL.looksLikeURL(input))
        }
        for (input, expected) in [
            ("/Users/me/notes/README.html", "file:///Users/me/notes/README.html"),
            ("  /Users/me/My Notes/a b.html  ", "file:///Users/me/My%20Notes/a%20b.html"),
            ("/", "file:///"),
            ("/r/swift", "file:///r/swift"),
            ("/tmp/a#1?x=%20.html", "file:///tmp/a%231%3Fx=%2520.html"),
            ("/Users/me/dir/", "file:///Users/me/dir/"),
        ] {
            #expect(TypedURL.fromInput(input, home: "/Users/me") == expected)
        }
        #expect(TypedURL.pinnedDestination("/tmp/a.html") == "file:///tmp/a.html")
        #expect(TypedURL.navigation(typed: "/Users/me/a b.html", rowURL: nil, rowIsForTyped: false) == "file:///Users/me/a%20b.html")
    }

    @Test(arguments: [
        ("example.org/new?q=1", "https://example.org/new?q=1" as String?),
        ("  https://Example.com/a#b  ", "https://Example.com/a#b"),
        ("localhost:3000", "http://localhost:3000"),
        ("192.168.1.1/admin", "http://192.168.1.1/admin"),
        ("file:///tmp/a.html", "file:///tmp/a.html"),
        ("about:blank", "about:blank"),
        ("", nil),
        ("hello world", nil),
        ("notes", nil),
        ("javascript:alert(1)", nil),
        ("https://", nil),
        ("http:///path", nil),
    ])
    func pinnedDestination(input: String, url: String?) {
        #expect(TypedURL.pinnedDestination(input) == url)
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/512"))
    func textTypedPastAGoToRowIsSearchedUnlessItIsAnAddress() {
        // Still the row's text: the row's address.
        #expect(TypedURL.navigation(typed: "example.com", rowURL: "https://example.com/", rowIsForTyped: true) == "https://example.com/")
        // A comma typed before the rows caught up: not an address, so it is searched.
        #expect(TypedURL.navigation(typed: "example.com,", rowURL: "https://example.com/", rowIsForTyped: false) == nil)
        // More of an address typed past the row: that address.
        #expect(TypedURL.navigation(typed: "example.com/shop", rowURL: "https://example.com/", rowIsForTyped: false) == "https://example.com/shop")
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/545"), arguments: [
        ("chapter-2.16", false),
        ("3.14", false),
        ("v2.5", false),
        ("example.com", true),
        ("sub.example.co.uk/path", true),
        ("example.com:8080/a", true),
        ("192.168.1.1", true),
        ("localhost:3000", true),
    ])
    func aTopLevelDomainHasALetter(input: String, isAddress: Bool) {
        #expect(TypedURL.looksLikeURL(input) == isAddress)
    }

    /// Text without a scheme as Chrome's omnibox takes it (AutocompleteInput::Parse), and the scheme
    /// it opens on: http for what Chrome never upgrades to https (an IP address, a host with no known
    /// TLD, an address with a port). nil: searched.
    @Test(arguments: [
        // A trailing slash makes an address: an intranet short link.
        ("git/", "http://git/" as String?),
        ("go/standup/", "http://go/standup/"),
        // More than one of port, path, query and ref.
        ("wiki/Team-Page?tab=1", "http://wiki/Team-Page?tab=1"),
        ("go/standup#notes", "http://go/standup#notes"),
        // A port, a known TLD, or a subdomain of a special-use one.
        ("devbox:8080", "http://devbox:8080"),
        ("example.com:8080/a", "http://example.com:8080/a"),
        ("example.com", "https://example.com"),
        ("nas.local", "http://nas.local"),
        ("build.internal/x", "http://build.internal/x"),
        // IP addresses: four parts, or a trailing slash; two or three numbers or a zero first octet search.
        ("10.0.0.1", "http://10.0.0.1"),
        ("1.2/", "http://1.2/"),
        ("13.5/7.25", nil),
        ("0.1.2.3", nil),
        ("1/2", nil),
        // Unknown (one word, a word and a path, an unknown TLD): searched unless typed before.
        ("go/standup", nil),
        ("notes", nil),
        ("java.awt", nil),
        ("browser.tabs.closeButtons", nil),
        // A scheme, not a port.
        ("site:example.com", nil),
    ])
    func textWithoutASchemeIsReadAsChromeReadsIt(input: String, url: String?) {
        #expect((TypedURL.looksLikeURL(input) ? TypedURL.fromInput(input) : nil) == url)
    }

    /// Chrome's known intranet host (HistoryURLProvider::AsKnownIntranetURL): text it can't call opens
    /// when its host's address was entered in the bar before, on that scheme.
    @Test func anUnknownHostTypedBeforeOpens() {
        let typed = ["go": "http", "notes": "https"]
        #expect(TypedURL.looksLikeURL("go/standup", typedHosts: typed))
        #expect(TypedURL.fromInput("go/standup", typedHosts: typed) == "http://go/standup")
        #expect(TypedURL.fromInput("notes", typedHosts: typed) == "https://notes")
        #expect(!TypedURL.looksLikeURL("wiki/standup", typedHosts: typed))
        // Only what Chrome can't call: "1/2" is a search whatever was typed.
        #expect(!TypedURL.looksLikeURL("1/2", typedHosts: ["1": "http"]))
    }

    @Test func searchesAreNotAddresses() {
        #expect(!TypedURL.looksLikeURL("cra browser"))
        #expect(TypedURL.looksLikeURL("view-source:https://example.com"))
        #expect(TypedURL.fromInput("example.com") == "https://example.com")
        #expect(TypedURL.fromInput("localhost:3000/a") == "http://localhost:3000/a")
        #expect(TypedURL.fromInput("http://localhost:3000") == "http://localhost:3000")
        #expect(TypedURL.fromInput("mailto:a@example.com") == "mailto:a@example.com")
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/1248"), arguments: [
        ("localhosting.com", "https://localhosting.com"),
        ("localhosting.com:3000", "http://localhosting.com:3000"),
        ("localhost.evil.example/login", "http://localhost.evil.example/login"),
        ("localhost", "http://localhost"),
        ("localhost:3000", "http://localhost:3000"),
        ("localhost/path", "http://localhost/path"),
        ("localhost:3000/path?q#f", "http://localhost:3000/path?q#f"),
        ("localhost?q=1", "http://localhost?q=1"),
        ("localhost.", "http://localhost."),
        ("localhost:", "http://localhost:"),
        ("cra.localhost:18766", "http://cra.localhost:18766"),
        ("app.localhost", "http://app.localhost"),
        ("127.0.0.1:8080", "http://127.0.0.1:8080"),
    ])
    func localhostPrefixesFollowTheirOwnHost(input: String, url: String) {
        #expect(TypedURL.fromInput(input) == url)
    }

    @Test(.bug("https://github.com/VictorKildahl/cra/issues/1248"))
    func localhostPrefixesReachTypedDestinations() {
        for input in ["localhost@evil.example", "localhost:3000@evil.example", "localhostfoo", "user@example.com"] {
            #expect(!TypedURL.looksLikeURL(input))
            #expect(TypedURL.navigation(typed: input, rowURL: nil, rowIsForTyped: false) == nil)
            #expect(TypedURL.pinnedDestination(input) == nil)
            #expect(MobileSuggestions.destination(forTyped: input, engine: .google) == MobileSearch.google.searchURL(input))
        }
        for input in ["localhost@evil.example", "user@example.com"] {
            #expect(TypedURL.fromInput(input) == "https://" + input)
        }
        for input in ["localhosting.com", "localhost.evil.example/login", "localhost", "localhost:3000/path?q#f"] {
            #expect(TypedURL.looksLikeURL(input))
        }
        #expect(TypedURL.pinnedDestination("localhost.evil.example/login") == "http://localhost.evil.example/login")
        #expect(TypedURL.navigation(typed: "localhosting.com", rowURL: nil, rowIsForTyped: false) == "https://localhosting.com")
        #expect(MobileSuggestions.destination(forTyped: "localhosting.com:3000", engine: .google) == "http://localhosting.com:3000")
    }

}
