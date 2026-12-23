import AppKit

/// Web pages the Nook menu opens. Paste the real links here once they exist.
enum Links {
    /// Nook website's FAQ / help page.  e.g. "https://yoursite.com/#faq"
    static let help = ""
    /// Google Form for feedback.  e.g. "https://forms.gle/..."
    static let feedback = "https://forms.gle/mb5Vp7p1yrdxLLKr9"

    // Used until the links above are filled in.
    private static let helpFallback = "https://github.com/jyotisingh2027-art/Nook#readme"
    private static let feedbackFallback = "https://github.com/jyotisingh2027-art/Nook/issues/new"

    static func openHelp() {
        open(help.isEmpty ? helpFallback : help)
        Analytics.shared.send("Menu.help")
    }

    static func openFeedback() {
        open(feedback.isEmpty ? feedbackFallback : feedback)
        Analytics.shared.send("Menu.feedback")
    }

    private static func open(_ link: String) {
        if let url = URL(string: link) { NSWorkspace.shared.open(url) }
    }
}
