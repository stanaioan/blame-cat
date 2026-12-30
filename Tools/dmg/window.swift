import AppKit

// window <title>: the number of the Finder window with this title, also when it is on another Space.
let windows = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as! [[String: Any]]
for window in windows where window[kCGWindowOwnerName as String] as? String == "Finder" && window[kCGWindowName as String] as? String == CommandLine.arguments[1] {
    print(window[kCGWindowNumber as String]!)
}
