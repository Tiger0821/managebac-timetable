import SwiftUI
import WebKit
import LocalAuthentication
import Security

/* What is shown of the homework (ManageBac.swift reads it): a class's
   tasks, opened by clicking the class in the day's list; the Homework box,
   with what is due soonest across them all; the sign-in page; and the rows
   in Settings. */

// MARK: - Signing in

/// ManageBac's own sign-in page, in a sheet. Once it reaches a student page
/// the session is there, and the sheet goes. A parent's or a teacher's
/// account has no student pages: one already signed in on the phone, filled
/// in by the phone's saved passwords, went straight to /parent and the sheet
/// waited for ever. Such an account is said to be one, with the way out of
/// it, back to the login form.
///
/// The login that got to a student page is kept in the device's keychain,
/// behind Face ID on the phone and Touch ID on the Mac (`SavedLogin`), and
/// the next time the form comes up it is filled in and sent after one look
/// or one touch. It stays kept after signing out, as a bank's app keeps its
/// Face ID sign-in, until "Forget" or a password ManageBac turns down.
struct ManageBacSignIn: View {
    @State private var sheet = SignInPage()
    private var page: WebPage { sheet.page }
    /// The account the page landed in is a parent's or a teacher's: "parent" or "teacher".
    @State private var role: String?
    /// The account whose login is kept, when one is ("" when the keychain won't say whose).
    @State private var saved = SavedLogin.name
    @State private var filling = Filling.unasked
    /// ManageBac turned the kept password down, and it has been forgotten.
    @State private var turnedDown = false

    private enum Filling {
        /// The kept login hasn't been offered yet.
        case unasked
        /// Face ID or Touch ID is up.
        case asking
        /// The kept login has gone to ManageBac.
        case sent
        /// Offered, turned down at Face ID or Touch ID, or none: the form is there to type in.
        case done
    }

    /* ManageBac's form turns AutoFill off for the password and doesn't say
       the email box holds the account's name. A few lines of script, run on
       ManageBac's pages only, say what the two boxes are, so the phone's
       Passwords fills both at once, after Face ID. A passkey can't be
       offered: ManageBac has none, and the phone lets an app's web view use
       one only for a site that names the app as its own. */
    fileprivate static let autofill = """
        (() => {
          if (!location.hostname.endsWith('managebac.com')) return;
          const mark = () => {
            for (const box of document.querySelectorAll('input[name="login"], input[type="email"]'))
              box.setAttribute('autocomplete', 'username');
            for (const box of document.querySelectorAll('input[type="password"]'))
              box.setAttribute('autocomplete', 'current-password');
          };
          mark();
          // the form can be drawn again without a new page, after a wrong password
          new MutationObserver(mark).observe(document.documentElement, { childList: true, subtree: true });
        })();
        """

    /* What was sent from ManageBac's sign-in form, handed to the app as it
       goes. It runs in a world of the app's own, beside the page's: ManageBac's
       scripts can neither see it nor send to it. Kept only once the login
       has got to a student page.

       And when the phone's Passwords fills the form in, it is sent at once,
       with no tap on "Sign in". Passwords puts the whole password in in one
       go, and WebKit marks the box as filled by it; typing puts it in a
       letter at a time, and is left for "Sign in". */
    fileprivate static let catching = """
        (() => {
          if (location.hostname !== '\(ManageBac.school.host() ?? "")') return;
          const marked = box => { try { return box.matches(':-webkit-autofill'); } catch { return false; } };
          let before = 0;
          document.addEventListener('input', event => {
            const word = event.target;
            // window here is this world's own: ManageBac's scripts don't see it
            if (window.timetableSending || !(word instanceof HTMLInputElement) || word.type !== 'password') return;
            const jump = word.value.length - before;
            before = word.value.length;
            const name = word.form?.querySelector('input[name="login"]');
            if (!name?.value || !word.value || !(marked(word) || jump >= 4)) return;
            window.timetableSending = true;
            setTimeout(() => {
              const button = word.form.querySelector('[type="submit"]');
              button ? word.form.requestSubmit(button) : word.form.requestSubmit();
            }, 250);
          }, true);
          document.addEventListener('submit', event => {
            const form = event.target;
            const name = form.querySelector('input[name="login"]');
            const word = form.querySelector('input[type="password"]');
            if (!name || !word || !name.value || !word.value) return;
            const keep = form.querySelector('input[type="checkbox"][name="remember_me"]');
            window.webkit.messageHandlers.manageBacLogin.postMessage(
              { login: name.value, secret: word.value, keep: !!(keep && keep.checked) });
          }, true);
        })();
        """

    /// Fills the form with the kept login (`login`, `secret`, `keep`) and sends it, as a tap on "Sign in" would.
    private static let fillIn = """
        const form = document.querySelector('#session_form') || document.querySelector('input[type="password"]')?.form;
        const name = form?.querySelector('input[name="login"]');
        const word = form?.querySelector('input[type="password"]');
        if (!name || !word) return false;
        window.timetableSending = true;  // sent from here, not again by the Passwords watch
        const put = (box, value) => {
          box.focus();
          box.value = value;
          box.dispatchEvent(new Event('input', { bubbles: true }));
          box.dispatchEvent(new Event('change', { bubbles: true }));
        };
        put(name, login);
        put(word, secret);
        const remember = form.querySelector('input[type="checkbox"][name="remember_me"]');
        if (remember && remember.checked !== keep) remember.click();
        const button = form.querySelector('[type="submit"]');
        button ? form.requestSubmit(button) : form.requestSubmit();
        return true;
        """

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sign in to ManageBac")
                        .font(.headline)
                    if let role {
                        Text("This is a \(role)'s account. Timetable reads a student's homework: sign in with your own.")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Use Another Account") {
                            Task {
                                await Homework.shared.signOut()
                                self.role = nil
                                _ = page.load(ManageBac.login)
                            }
                        }
                        .buttonStyle(PillButtonStyle(compact: true))
                        .padding(.top, 4)
                    } else {
                        note
                    }
                }
                Spacer(minLength: 0)
                Button("Cancel") { Homework.shared.signingIn = false }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(16)
            Divider()
            WebView(page)
                .overlay {
                    if page.isLoading && page.url == nil { ProgressView() }
                }
        }
        #if os(macOS)
        .frame(width: 520, height: 680)
        #endif
        .onAppear { _ = page.load(ManageBac.login) }
        .onChange(of: page.url) { _, url in
            // where it has got to: the address, never what is typed
            let path = url?.path() ?? "nothing"
            ManageBac.log.notice("the sign-in page is at \(path, privacy: .public)")
            guard let url, url.host() == ManageBac.school.host() else { return }
            if url.path().hasPrefix("/student") {
                role = nil
                if let login = sheet.catcher.caught {
                    SavedLogin.save(login)
                    saved = SavedLogin.name
                    sheet.catcher.caught = nil
                }
                Task { await Homework.shared.signedIn() }
            } else if let other = ["parent", "teacher"].first(where: { url.path().hasPrefix("/\($0)") }) {
                role = other
                sheet.catcher.caught = nil
            }
        }
        .onChange(of: page.isLoading) { _, loading in
            guard !loading, let url = page.url, url.host() == ManageBac.school.host() else { return }
            let path = url.path()
            if filling == .unasked, saved != nil, path.hasPrefix("/login") {
                useSaved()
            } else if filling == .sent, path.hasPrefix("/login") || path.hasPrefix("/sessions") {
                Task { await lookForTurnDown() }
            }
        }
    }

    /// Under the title: what becomes of the password.
    @ViewBuilder private var note: some View {
        let unlock = SavedLogin.unlock
        if turnedDown {
            Text("ManageBac turned the kept password down, so Timetable has forgotten it. Type it in, and it will be kept again.")
                .font(.footnote)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        } else if saved != nil {
            Text("Your login is kept on this \(SavedLogin.device) alone, behind \(unlock.name), and signs you in \(unlock.how).")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            #if os(iOS)
            Text("Fill your login in once with Passwords and you are signed in; it is then kept on this \(SavedLogin.device) alone, behind \(unlock.name), to sign you in \(unlock.how).")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            #else
            Text("Sign in once and your login is kept on this \(SavedLogin.device) alone, behind \(unlock.name), to sign you in \(unlock.how) after that.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            #endif
        }
        if let saved, filling != .asking, filling != .sent, page.url?.path().hasPrefix("/login") == true {
            HStack(spacing: 8) {
                Button(saved.isEmpty ? "Sign In with \(unlock.name)" : "Sign In as \(saved)", systemImage: unlock.symbol) { useSaved() }
                    .buttonStyle(PillButtonStyle(compact: true))
                Button("Forget", role: .destructive) {
                    SavedLogin.forget()
                    self.saved = nil
                }
                .buttonStyle(PillButtonStyle(compact: true))
            }
            .padding(.top, 4)
        }
    }

    /// Face ID or Touch ID, then the kept login into the form and off to ManageBac.
    private func useSaved() {
        filling = .asking
        Task {
            guard let login = await SavedLogin.read() else {
                // Face ID or Touch ID turned down, or the login is gone: the form is there to type in
                saved = SavedLogin.name
                filling = .done
                return
            }
            let sent = try? await page.callJavaScript(
                Self.fillIn,
                arguments: ["login": login.name, "secret": login.password, "keep": login.remember],
                contentWorld: .defaultClient)
            filling = (sent as? Bool) == true ? .sent : .done
            ManageBac.log.notice("the kept login was \((sent as? Bool) == true ? "sent" : "not sent", privacy: .public)")
        }
    }

    /// Back at the form after the kept login was sent. ManageBac draws it
    /// afresh, with the password box empty, when it turns a password down;
    /// when the page simply didn't load, the old form is still there, filled.
    private func lookForTurnDown() async {
        let empty = try? await page.callJavaScript(
            "const box = document.querySelector('input[type=\"password\"]'); return !!box && !box.value;",
            contentWorld: .defaultClient)
        guard (empty as? Bool) == true else { return }
        ManageBac.log.notice("ManageBac turned the kept login down")
        SavedLogin.forget()
        saved = nil
        filling = .done
        turnedDown = true
    }
}

/// The sign-in sheet's web page, with the scripts it runs.
@MainActor
private final class SignInPage {
    let page: WebPage
    let catcher: LoginCatcher

    init() {
        let configuration = WebPage.Configuration()
        let scripts = configuration.userContentController
        scripts.addUserScript(
            WKUserScript(source: ManageBacSignIn.autofill, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        let catcher = LoginCatcher()
        self.catcher = catcher
        scripts.addUserScript(
            WKUserScript(source: ManageBacSignIn.catching, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient))
        scripts.add(catcher, contentWorld: .defaultClient, name: "manageBacLogin")
        page = WebPage(configuration: configuration)
    }
}

/// Hears what the sign-in form sent, from ManageBac's own page and nowhere else.
@MainActor
private final class LoginCatcher: NSObject, WKScriptMessageHandler {
    var caught: SavedLogin.Login?

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        let origin = message.frameInfo.securityOrigin
        guard message.frameInfo.isMainFrame,
              origin.protocol == "https", origin.host == ManageBac.school.host(),
              let body = message.body as? [String: Any],
              let name = body["login"] as? String, let password = body["secret"] as? String,
              !name.isEmpty, !password.isEmpty
        else { return }
        caught = .init(name: name, password: password, remember: body["keep"] as? Bool ?? false)
    }
}

/// The ManageBac login, kept in the keychain: on this device alone (never
/// in iCloud, nor in a backup), only while it has a passcode or password,
/// and read only after Face ID or Touch ID, or that passcode or password.
enum SavedLogin {
    struct Login {
        var name: String
        var password: String
        /// "Remember me" was ticked.
        var remember: Bool
    }

    private static var item: [String: Any] {
        var item: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: "com.tigercho.ManageBacTimetable.managebac"]
        #if os(macOS)
        // the iPhone's kind of keychain, which the Mac's older file keychain isn't: the only one that keeps an item behind Touch ID
        item[kSecUseDataProtectionKeychain as String] = true
        #endif
        return item
    }

    /// What unlocks the kept login here, its symbol, and how it signs you in.
    static let unlock: (name: String, symbol: String, how: String) = {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return ("Face ID", "faceid", "with one look")
        case .touchID: return ("Touch ID", "touchid", "with one touch")
        case .opticID: return ("Optic ID", "opticid", "with one look")
        default:
            #if os(macOS)
            return ("your Mac's password", "key.fill", "with your Mac's password")
            #else
            return ("your passcode", "key.fill", "with your passcode")
            #endif
        }
    }()

    #if os(macOS)
    static let device = "Mac"
    #else
    @MainActor static var device: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }
    #endif

    static func save(_ login: Login) {
        forget()
        guard let access = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .userPresence, nil)
        else { return }
        var new = item
        new[kSecAttrAccount as String] = login.name
        new[kSecValueData as String] = Data(login.password.utf8)
        new[kSecAttrGeneric as String] = Data([login.remember ? 1 : 0])
        new[kSecAttrAccessControl as String] = access
        let status = SecItemAdd(new as CFDictionary, nil)
        ManageBac.log.notice("keeping the login: \(status == errSecSuccess ? "kept" : "not kept, \(status)", privacy: .public)")
    }

    /// Whose login is kept, asked without Face ID or Touch ID: nil when none
    /// is, "" when the keychain will say there is one but not whose.
    static var name: String? {
        let context = LAContext()
        context.interactionNotAllowed = true
        var query = item
        query[kSecReturnAttributes as String] = true
        query[kSecUseAuthenticationContext as String] = context
        var found: CFTypeRef?
        switch SecItemCopyMatching(query as CFDictionary, &found) {
        case errSecSuccess: return (found as? [String: Any])?[kSecAttrAccount as String] as? String ?? ""
        case errSecItemNotFound: return nil
        default: return ""  // there, but not to be looked at without Face ID or Touch ID
        }
    }

    /// The kept login, after Face ID or Touch ID (or the passcode or password); nil when it was turned down or there is none.
    static func read() async -> Login? {
        let item = item
        return await Task.detached { () -> Login? in
            let context = LAContext()
            context.localizedReason = "Sign in to ManageBac"
            var query = item
            query[kSecReturnAttributes as String] = true
            query[kSecReturnData as String] = true
            query[kSecUseAuthenticationContext as String] = context
            var found: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &found)
            guard status == errSecSuccess,
                  let attributes = found as? [String: Any],
                  let name = attributes[kSecAttrAccount as String] as? String,
                  let data = attributes[kSecValueData as String] as? Data,
                  let password = String(data: data, encoding: .utf8)
            else {
                ManageBac.log.notice("the kept login wasn't read: \(status, privacy: .public)")
                return nil
            }
            let remember = (attributes[kSecAttrGeneric as String] as? Data)?.first == 1
            return Login(name: name, password: password, remember: remember)
        }.value
    }

    static func forget() {
        SecItemDelete(item as CFDictionary)
    }
}

/* Where ManageBac is read from, out of sight. The phone puts a web page
   that is in no window to sleep before it has finished loading, so the page
   being read from is given a place in one while it is read: a point across,
   and not seen or touched. The Mac reads from a page in no window. */
struct ManageBacReading: View {
    var body: some View {
        if let page = Homework.shared.reading {
            WebView(page)
                .frame(width: 1, height: 1)
                .opacity(0.01)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - One class

/// The homework of the class in a block of the day: what is due from today on.
struct HomeworkList: View {
    let segment: Segment
    let now: Date

    var body: some View {
        let homework = Homework.shared
        let start = Timetable.calendar.startOfDay(for: now)
        var seen = Set<String>()
        let tasks = segment.lessons.flatMap { homework.tasks(for: $0.subject, from: start) }
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.due < $1.due }
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(segment.tint)
                    .frame(width: 4, height: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(segment.title)
                        .font(.headline)
                    Text("Homework")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                }
            }
            switch homework.status {
            case .signedOut:
                ConnectPrompt(text: "Sign in to ManageBac to see what's set for each class.")
            case .expired, .signedIn:
                if homework.status == .expired {
                    ConnectPrompt(text: "Signed out of ManageBac. This is what it said last.", again: true)
                }
                if tasks.isEmpty {
                    Text(homework.fetched == nil ? "Looking…" : "Nothing due.")
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(tasks) { task in
                                TaskDetail(task: task, now: now, tint: segment.tint)
                                if task.id != tasks.last?.id { Divider() }
                            }
                        }
                        // a lane of its own for the scroll bar, which was drawn over the dates
                        .padding(.trailing, 14)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: 420)
                }
                UpdatedLine()
            }
        }
        .padding(18)
        #if os(macOS)
        .frame(width: 380)
        #else
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #endif
        .presentationDetents([.medium, .large])
    }
}

/// One task in full: its title, when it is due and the arrow that opens it
/// in ManageBac, what kind it is, and the start of what it says.
struct TaskDetail: View {
    let task: HomeworkTask
    let now: Date
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(task.title)
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(task.dueText(at: now))
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(task.isSoon(at: now) ? Color.red : .secondary)
                // the arrow alone: under every task, "Open in ManageBac" in words was too many
                if let link = task.link {
                    Link(destination: link) {
                        Image(systemName: "arrow.up.right.square")
                    }
                    .font(.footnote.weight(.semibold))
                    .focusEffectDisabled()
                    .help("Open in ManageBac")
                    .accessibilityLabel("Open in ManageBac")
                }
            }
            if !task.kind.isEmpty {
                Text(task.kind)
                    .font(.caption2.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(tint)
            }
            if !task.detail.isEmpty {
                Text(task.detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension HomeworkTask {
    /// Due by the end of tomorrow, and not yet past.
    func isSoon(at now: Date) -> Bool {
        let cal = Timetable.calendar
        guard let end = cal.date(byAdding: .day, value: 2, to: cal.startOfDay(for: now)) else { return false }
        return due >= now && due < end
    }
}

/// The count of a class's tasks due this week, at the end of its row.
struct HomeworkBadge: View {
    let segment: Segment
    let tint: Color

    var body: some View {
        let homework = Homework.shared
        let now = Date.now
        let cal = Timetable.calendar
        let end = cal.date(byAdding: .day, value: 7, to: cal.startOfDay(for: now))!
        var seen = Set<String>()
        let count = segment.lessons.flatMap { homework.tasks(for: $0.subject, from: now) }
            .filter { $0.due < end && seen.insert($0.id).inserted }.count
        if count > 0 {
            Label("\(count)", systemImage: "checklist")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(tint.opacity(0.16), in: .capsule)
                .accessibilityLabel("\(count) due this week")
        }
    }
}

// MARK: - The Homework box

/// What is due soonest, across every class.
struct HomeworkCard: View {
    let now: Date

    @Environment(\.pageStyle) private var style
    var body: some View {
        let homework = Homework.shared
        let start = Timetable.calendar.startOfDay(for: now)
        let due = homework.tasks.filter { $0.due >= start }.prefix(6)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Homework", systemImage: "checklist")
                    .boxTitle(.indigo)
                Spacer()
                if homework.isLoading { ProgressView().controlSize(.small) }
            }
            switch homework.status {
            case .signedOut:
                Text(style.isGlass ? "Hold a class to see what's set for it, once Timetable can read your ManageBac."
                     : "Click a class to see what's set for it, once Timetable can read your ManageBac.")
                    // in the size the holiday box's lines are, under Glow, whose face is wide
                    .font(style.isGlass ? .footnote : .subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ConnectPrompt(text: nil)
            case .expired, .signedIn:
                if homework.status == .expired {
                    ConnectPrompt(text: "Signed out of ManageBac.", again: true)
                }
                if due.isEmpty {
                    if let problem = homework.problem, !homework.isLoading {
                        // a look that failed says so, and can be tried again, rather than looking on
                        Text(problem)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Try Again") { Task { await homework.refresh(force: true) } }
                            .buttonStyle(PillButtonStyle(compact: true))
                    } else {
                        Text(homework.fetched == nil ? "Looking…" : "Nothing due.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(Array(due)) { task in
                    HomeworkRow(task: task, now: now)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .box(tint: Color.indigo.opacity(0.08))
    }
}

/// One task in the box: its class's colour, its title, the class and when
/// it is due. Clicked, it opens in full.
private struct HomeworkRow: View {
    let task: HomeworkTask
    let now: Date
    @State private var open = false
    @Environment(\.pageStyle) private var style

    var body: some View {
        let homework = Homework.shared
        let subject = homework.subject(of: task)
        let tint = style.isGlass ? Color.white.opacity(0.5) : subject.map(Timetable.tint(for:)) ?? .secondary
        let course = subject.map(Timetable.shortName)
            ?? homework.classes.first { $0.id == task.classID }?.name ?? ""
        Button {
            open = true
        } label: {
            HStack(spacing: 10) {
                Capsule()
                    .fill(tint)
                    .frame(width: 4, height: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text(task.title)
                        .font(style.isGlass ? .heavy(.subheadline) : .subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text(course)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Text(task.dueText(at: now))
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    // under Glow, what is due soon is in the white Wrapped keeps for what needs you
                    .foregroundStyle(task.isSoon(at: now) ? (style.isGlass ? Color.white : .red) : .secondary)
                    .lineLimit(1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $open) {
            TaskDetail(task: task, now: now, tint: tint)
                .padding(18)
                #if os(macOS)
                .frame(width: 360)
                #else
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                #endif
                .presentationDetents([.medium])
        }
    }
}

/// The way in: a line saying why, and the button that opens the sign-in page.
/// From inside a class's sheet or popover, that goes first: a phone shows one
/// sheet at a time, and the sign-in page asked for over it never came.
private struct ConnectPrompt: View {
    let text: String?
    var again = false
    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let text {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(again ? "Sign In Again" : "Connect ManageBac") {
                guard isPresented else {
                    Homework.shared.signingIn = true
                    return
                }
                dismiss()
                Task {
                    try? await Task.sleep(for: .milliseconds(500))
                    Homework.shared.signingIn = true
                }
            }
            .buttonStyle(PillButtonStyle())
        }
    }
}

/// When the homework was last read, and a way to read it again now.
private struct UpdatedLine: View {
    var body: some View {
        let homework = Homework.shared
        HStack(spacing: 6) {
            if let fetched = homework.fetched {
                Text("Updated \(Timetable.hhmm(fetched))")
            }
            Spacer()
            if homework.isLoading {
                ProgressView().controlSize(.small)
            } else {
                Button("Refresh") { Task { await homework.refresh(force: true) } }
                    .buttonStyle(.borderless)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

// MARK: - Settings

/* The ManageBac rows of Settings, the same on the phone and the Mac: whether
   it is signed in, how much it read and when it last looked. */
struct ManageBacSettings: View {
    var body: some View {
        let homework = Homework.shared
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(homework.status == .signedOut ? "Not connected" : homework.status == .expired ? "Signed out" : "Connected")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(statusLine)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if homework.status == .signedIn {
                    Button("Refresh") { Task { await homework.refresh(force: true) } }
                        .disabled(homework.isLoading)
                    Button("Sign Out") { Task { await homework.signOut() } }
                } else {
                    Button(homework.status == .expired ? "Sign In Again" : "Sign In") { homework.signingIn = true }
                }
            }
            if let problem = homework.problem {
                Text(problem)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    private var statusLine: String {
        let homework = Homework.shared
        switch homework.status {
        case .signedOut: return "Sign in to see each class's homework. Timetable reads kueishan.managebac.com."
        case .expired: return "ManageBac's session ran out; sign in again to keep the homework up to date."
        case .signedIn:
            let when = homework.fetched.map { " · updated \(Timetable.hhmm($0))" } ?? ""
            return "\(homework.tasks.count) tasks in \(homework.classes.count) classes\(when)"
        }
    }
}
