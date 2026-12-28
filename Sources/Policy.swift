import Foundation

// Pure decision logic. Nothing here touches CoreAudio, so it is tested without real devices.

enum Transport: Equatable {
    case builtIn, bluetooth
    case other(String)  // CoreAudio four-char transport code, e.g. "usb", "virt"

    var label: String {
        switch self {
        case .builtIn: return "built-in"
        case .bluetooth: return "bluetooth"
        case .other(let code): return code
        }
    }
}

struct Device: Equatable {
    let id: UInt32
    let uid: String
    let name: String
    let transport: Transport
    let hasInput: Bool

    /// Worth going back to on its own. Virtual devices, AirPlay and an iPhone's microphone can be
    /// silent or gone by then, so the guard only uses those through --prefer.
    var isPhysicalMic: Bool {
        guard hasInput else { return false }
        switch transport {
        case .builtIn: return true
        case .bluetooth: return false
        case .other(let code): return ["usb", "thun", "pci", "1394", "hdmi", "dprt", "eavb"].contains(code)
        }
    }
}

enum Decision: Equatable {
    case keep(String)  // why nothing changes
    case switchTo(Device)
}

/// Decides what the default input should be. It only ever moves *away* from a Bluetooth mic, to the
/// first one connected of: the `prefer` names, the last mic in use (`lastUsed`, a UID), the built-in.
func decide(devices: [Device], defaultInputID: UInt32, lidClosed: Bool,
            prefer: [String] = [], lastUsed: String? = nil, paused: Bool = false) -> Decision {
    if paused { return .keep("guard is paused") }
    guard let current = devices.first(where: { $0.id == defaultInputID }) else {
        return .keep("no default input device")
    }
    guard current.transport == .bluetooth else { return .keep("default input is not Bluetooth") }

    // A MacBook's built-in mic is hardware-disconnected while the lid is closed: picking it would
    // silently mute the user, which is worse than hands-free quality.
    // ponytail: every built-in input counts as the lid mic, so a wired headset on the jack is
    // skipped too while the lid is closed. Tell them apart by UID if that ever bites someone.
    let usable = devices.filter {
        $0.hasInput && $0.transport != .bluetooth && !(lidClosed && $0.transport == .builtIn)
    }
    for pattern in prefer {
        if let match = usable.first(where: { $0.name.localizedCaseInsensitiveContains(pattern) }) {
            return .switchTo(match)
        }
    }
    if let last = usable.first(where: { $0.uid == lastUsed }) { return .switchTo(last) }
    if let builtIn = usable.first(where: { $0.transport == .builtIn }) { return .switchTo(builtIn) }
    return .keep(lidClosed ? "lid is closed and no preferred or recent input is connected"
                           : "no preferred, recent or built-in input is connected")
}

/// Circuit breaker: if something keeps re-selecting the Bluetooth mic, stop fighting it for a
/// while instead of flapping the audio route back and forth.
struct Backoff {
    var maxSwitches = 5
    var window: TimeInterval = 10
    var pause: TimeInterval = 60
    private var recent: [Date] = []
    private var blockedUntil = Date.distantPast

    func isBlocked(_ now: Date) -> Bool { now < blockedUntil }

    /// True if a switch may happen now (and counts it).
    mutating func allow(_ now: Date) -> Bool {
        if isBlocked(now) { return false }
        recent = recent.filter { now.timeIntervalSince($0) < window }
        if recent.count >= maxSwitches {
            blockedUntil = now.addingTimeInterval(pause)
            recent = []
            return false
        }
        recent.append(now)
        return true
    }
}

/// What the app's panel says, in the Mac's language (see App/es.lproj). Pure, so that every case is tested
/// without a screen.
struct PanelText: Equatable {
    let symbol: String  // SF Symbol
    let title: String
    let detail: String
    var isWarning: Bool { symbol == "exclamationmark.triangle.fill" }

    init(symbol: String, title: String.LocalizationValue, detail: String.LocalizationValue) {
        self.symbol = symbol
        self.title = String(localized: title)
        self.detail = String(localized: detail)
    }

    static func warning(_ title: String.LocalizationValue, _ detail: String.LocalizationValue) -> PanelText {
        PanelText(symbol: "exclamationmark.triangle.fill", title: title, detail: detail)
    }
}

/// `headsetApp` is the app using a Bluetooth mic right now, `gaveUp` whether the back-off is on, and
/// `watching` whether CoreAudio accepted the listeners.
func panelText(input: Device?, decision: Decision = .keep(""), paused: Bool = false, headsetApp: String? = nil,
               gaveUp: Bool = false, lidClosed: Bool = false, watching: Bool = true) -> PanelText {
    let onHeadset = input?.transport == .bluetooth
    if paused {
        return PanelText(symbol: "pause.circle.fill", title: "Protection is paused", detail: onHeadset
            ? "macOS is using the microphone on “\(input?.name ?? "")”. While an app uses it, everything will sound worse."
            : "If you connect your headphones, macOS may use their microphone and lower the sound quality.")
    }
    if !watching {
        return .warning("Can’t monitor your audio", "macOS isn’t responding. Trying again in a few seconds.")
    }
    if let headsetApp {
        return .warning("\(headsetApp) is using your headphones’ microphone",
                        "That’s why it sounds worse. Choose another microphone in that app or restart the recording.")
    }
    if onHeadset, case .switchTo = decision {
        return .warning("The microphone is still on your headphones", gaveUp
            ? "Another app keeps choosing it. Trying again in a minute."
            : "macOS didn’t allow the change. Try choosing another one below.")
    }
    if onHeadset {
        return .warning("No other microphone available", lidClosed
            ? "With the lid closed, your Mac’s microphone doesn’t work. Open it or connect another one."
            : "Connect one so your headphones keep their quality.")
    }
    return PanelText(symbol: "checkmark.shield.fill", title: "Protection is on",
                     detail: input.map { "macOS is using “\($0.name)” instead of your headphones’ microphone." }
                         ?? "No microphone is connected.")
}

struct Options: Equatable {
    var command = "help"
    var dryRun = false
    var prefer: [String] = []
}

struct UsageError: Error, Equatable { let message: String }

let commands = ["status", "once", "run", "pause", "resume", "restore", "help"]

func parseArgs(_ args: [String]) throws -> Options {
    var options = Options()
    var rest = args[...]
    while let arg = rest.popFirst() {
        switch arg {
        case "--dry-run": options.dryRun = true
        case "--prefer":
            guard let name = rest.popFirst(), !name.isEmpty, !name.hasPrefix("--") else {
                throw UsageError(message: "--prefer needs a device name")
            }
            options.prefer.append(name)
        case "-h", "--help": options.command = "help"
        case _ where commands.contains(arg): options.command = arg
        default: throw UsageError(message: "unknown argument: \(arg)")
        }
    }
    return options
}
