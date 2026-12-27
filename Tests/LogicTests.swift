import Foundation
import JavaScriptCore

// Checks for the pure functions: break rounds, schedule firing, streaks and formatting.
// Run with ./test.sh. Nothing here touches the lock, so it never locks the Mac.

var failures = 0

func check<T: Equatable>(_ got: T, _ want: T, _ what: String, line: Int = #line) {
    if got != want {
        failures += 1
        print("FAIL line \(line): \(what): got \(got), want \(want)")
    }
}

let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

func date(_ y: Int, _ mo: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0, _ s: Int = 0) -> Date {
    utc.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
}

func breakTests() {
    let min = 60.0
    // Session end and round count, from the spec's examples.
    for (total, plan, end, rounds) in [
        (120.0, BreakPlan.long, 110.0, 2),  // W50 B10 W50, trailing break dropped
        (90, .short, 85, 3),                // W25 B5 ×3, last break dropped
        (100, .long, 100, 2),               // W50 B10 W40
        (30, .short, 25, 1),                // W25, no trailing break
        (60, .long, 50, 1),
        (10, .short, 10, 1),                // shorter than one work block
        (45, .none, 45, 1),
    ] {
        let p = sessionPhase(total: total * min, plan: plan, elapsed: 0)
        check(p.sessionEnd, end * min, "\(Int(total)) min \(plan.title) ends at")
        check(p.rounds, rounds, "\(Int(total)) min \(plan.title) rounds")
    }

    // Where a 120-min 50+10 session stands over time.
    func at(_ m: Double) -> SessionPhase { sessionPhase(total: 120 * min, plan: .long, elapsed: m * min) }
    check(at(0), SessionPhase(onBreak: false, round: 1, rounds: 2, phaseEnd: 50 * min, sessionEnd: 110 * min), "start")
    check(at(49.9).onBreak, false, "just before the break")
    check(at(50), SessionPhase(onBreak: true, round: 1, rounds: 2, phaseEnd: 60 * min, sessionEnd: 110 * min), "break starts")
    check(at(60), SessionPhase(onBreak: false, round: 2, rounds: 2, phaseEnd: 110 * min, sessionEnd: 110 * min), "round 2")
    check(at(110).onBreak, false, "no break at the end")
    check(at(500).phaseEnd, 110 * min, "elapsed past the end clamps")
    check(at(-5).round, 1, "negative elapsed clamps")
    check(sessionPhase(total: 0, plan: .short, elapsed: 0).sessionEnd, 0, "zero total")
}

func scheduleTests() {
    let mon = date(2026, 10, 26)  // a Monday
    check(utc.component(.weekday, from: mon), 2, "test date is a Monday")
    let s = Schedule(days: [2, 4], hour: 10, minute: 0, appID: "com.google.Chrome", minutes: 75)
    let id = s.id.uuidString
    func due(_ now: Date, _ last: [String: String] = [:]) -> Bool {
        !dueSchedules([s], now: now, lastFired: last, calendar: utc).isEmpty
    }
    check(due(date(2026, 10, 26, 10, 0, 0)), true, "fires at the start")
    check(due(date(2026, 10, 26, 10, 1, 59)), true, "fires up to 2 min late")
    check(due(date(2026, 10, 26, 10, 2, 0)), false, "not 2 min after")
    check(due(date(2026, 10, 26, 9, 59, 59)), false, "not before")
    check(due(date(2026, 10, 27, 10, 0, 30)), false, "not on Tuesday")
    check(due(date(2026, 10, 28, 10, 0, 30)), true, "Wednesday")
    check(due(date(2026, 10, 26, 10, 0, 30), [id: "2026-10-26"]), false, "already fired today")
    check(due(date(2026, 10, 26, 10, 0, 30), [id: "2026-10-21"]), true, "fired last week")
    check(dayKey(date(2026, 3, 7, 23, 59), calendar: utc), "2026-03-07", "day key")
}

func historyTests() {
    func session(_ d: Int, finished: Bool = true, minutes: Double = 30) -> Session {
        let start = date(2026, 10, d, 12)
        return Session(start: start, end: start.addingTimeInterval(minutes * 60), mode: "timer", app: "Chrome", finished: finished)
    }
    let now = date(2026, 10, 25, 18)
    check(streakDays([], now: now, utc), 0, "no history")
    check(streakDays([session(25), session(24), session(23)], now: now, utc), 3, "three days in a row")
    check(streakDays([session(24), session(23)], now: now, utc), 2, "nothing yet today keeps yesterday's streak")
    check(streakDays([session(25), session(23)], now: now, utc), 1, "a gap ends the streak")
    check(streakDays([session(25), session(24, finished: false)], now: now, utc), 1, "emergency exits don't count")
    check(streakDays([session(22)], now: now, utc), 0, "old streak is over")
    check(minutesLocked([session(25), session(24, minutes: 45), session(10)], since: startOfWeek(now, utc)), 75, "minutes this week")
    check(hoursMinutes(45), "45M", "minutes")
    check(hoursMinutes(80), "1H 20M", "hours")
    check(clock(65), "01:05", "clock")
    check(clock(3725), "1:02:05", "clock with hours")

    // Edges: streaks cross month boundaries; the week window includes its first instant.
    let early = date(2026, 11, 2, 9)
    func sessionOn(_ m: Int, _ d: Int) -> Session {
        let start = date(2026, m, d, 12)
        return Session(start: start, end: start.addingTimeInterval(30 * 60), mode: "timer", app: "Chrome", finished: true)
    }
    check(streakDays([sessionOn(11, 2), sessionOn(11, 1), sessionOn(10, 31), sessionOn(10, 30)], now: early, utc), 4, "streak crosses a month boundary")
    let weekStart = startOfWeek(early, utc)
    let atStart = Session(start: weekStart, end: weekStart.addingTimeInterval(20 * 60), mode: "timer", app: "Chrome", finished: true)
    let justBefore = Session(start: weekStart.addingTimeInterval(-1), end: weekStart.addingTimeInterval(20 * 60), mode: "timer", app: "Chrome", finished: true)
    check(minutesLocked([atStart], since: weekStart), 20, "session starting exactly at the window start counts")
    check(minutesLocked([justBefore], since: weekStart), 0, "session starting just before the window doesn't")
    check(hoursMinutes(60), "1H 0M", "exactly an hour")
    check(clock(3600), "1:00:00", "exactly an hour on the clock")
}

/// Course presets and the forgiving link matching used to find them.
func courseTests() {
    let sql = courses[0]
    check(sql.index(ofPath: "/lesson/select_queries_introduction"), 0, "first lesson by path")
    check(sql.index(ofPath: "/lesson/dropping_tables"), sql.lessons.count - 1, "last lesson by path")
    check(sql.index(ofURL: "https://sqlbolt.com/lesson/select_queries_with_joins"), 5, "lesson by URL")
    check(sql.index(ofURL: "https://sqlbolt.com/lesson/select_queries_with_joins?x=1#top"), 5, "query and fragment ignored")
    check(sql.index(ofPath: "/lesson/not_a_lesson"), nil, "unknown lesson")
    check(sql.index(ofPath: "/"), nil, "root path has no lesson")
    check(course(forURL: "https://www.sqlbolt.com/lesson/inserting_rows")?.name, "SQLBolt", "www host matches course")
    check(course(forURL: "https://learn.sqlbolt.com/")?.name, "SQLBolt", "subdomain matches course")
    check(course(forURL: "https://notsqlbolt.com/")?.name, nil, "host boundary required")
    check(course(forURL: "https://sqlbolt.com.evil.com/")?.name, nil, "suffix spoof rejected")
    check(siteAnchor("https://www.example.com/a"), "example.com", "www stripped from host")
    check(normalizeLink(" HTTPS://www.SQLBolt.com/lesson/end/ "), "sqlbolt.com/lesson/end", "normalize link")
    check(normalizeLink("http://sqlbolt.com///"), "sqlbolt.com", "trailing slashes removed")
    anchorAndEscapeTests()
}

func anchorAndEscapeTests() {
    check(pageAnchor("https://www.youtube.com/watch?v=abc123&t=5"), "v=abc123", "youtube anchor is the video id")
    check(pageAnchor("https://m.youtube.com/watch?v=abc123"), "v=abc123", "youtube subdomain anchor")
    check(pageAnchor("https://youtu.be/abc123"), "v=abc123", "short youtube link anchor")
    check(pageAnchor("https://notyoutube.com/watch?v=abc123"), "notyoutube.com/watch", "look-alike host is not treated as youtube")
    check(pageAnchor("https://sqlbolt.com/lesson/end?x=1"), "sqlbolt.com/lesson/end", "other pages anchor on host + path")
    check(esc("say \"hi\" \\ now"), "say \\\"hi\\\" \\\\ now", "AppleScript string escaping")
    check(jsString("a\"b\\c\nd"), "\"a\\\"b\\\\c\\nd\"", "JS string literal escaping")
    check(pageHasTextJS("It's \"fine\"").contains("it's \\\"fine\\\""), true, "phrase is lowercased and escaped in probe")
}

@main
enum LogicTests {
    static func main() {
        leetCodeProbeTests()
        websiteAndLeetCodeTests()
        breakTests()
        scheduleTests()
        historyTests()
        courseTests()
        if failures > 0 {
            print("\(failures) failed")
            exit(1)
        }
        print("All logic tests passed")
    }
}

func websiteAndLeetCodeTests() {
    check(websiteHost(" HTTPS://WWW.SoundCloud.com/you/likes "), "soundcloud.com", "normalize website")
    check(websiteHost("javascript:alert(1)"), nil, "reject invalid scheme")
    check(websiteHost("https://soundcloud.com@evil.com"), nil, "reject credentials")
    let hosts: Set<String> = ["soundcloud.com", "claude.ai", "leetcode.com"]
    check(websiteAllowed("https://m.soundcloud.com/song", hosts: hosts), true, "allow subdomain")
    check(websiteAllowed("https://soundcloud.com.evil.com", hosts: hosts), false, "reject suffix spoof")
    check(websiteAllowed("https://evil.com/?next=soundcloud.com", hosts: hosts), false, "reject query spoof")
    check(websiteAllowed("https://notsoundcloud.com", hosts: hosts), false, "require host boundary")
    check(websiteAllowed("file:///soundcloud.com", hosts: hosts), false, "reject local file")
    check(leetCodeProblem("https://leetcode.com/problems/two-sum/description/"), "two-sum", "problem slug")
    check(leetCodeProblem("https://leetcode.com/problems/two-sum"), "two-sum", "slug without slash")
    check(leetCodeProblem("https://leetcode.com.evil.com/problems/two-sum/"), nil, "real LeetCode host required")
    check(leetCodeProblem("https://leetcode.com/problemset/"), nil, "problem required")
    let start = Date(timeIntervalSince1970: 1000)
    check(leetCodeAccepted(#"[{"status_display":"Accepted","timestamp":"1001"}]"#, since: start), true, "new accepted submission")
    check(leetCodeAccepted(#"[{"status_display":"Accepted","timestamp":"999"}]"#, since: start), false, "old accepted submission")
    check(leetCodeAccepted(#"[{"status_display":"Accepted","timestamp":"1000"}]"#, since: start), false, "same-second submission rejected")
    check(leetCodeAccepted(#"[{"status_display":"Wrong Answer","timestamp":"1001"}]"#, since: start), false, "failed submission")
    check(leetCodeAccepted("error", since: start), false, "network failure stays locked")
    check(leetCodeAccepted("pending", since: start), false, "pending stays locked")
    check(leetCodeAccepted("[]", since: start), false, "empty history stays locked")
}

/// Exercise the actual browser script with a fake page and submission endpoint.
func leetCodeProbeTests() {
    let context = JSContext()!
    context.evaluateScript("""
        var window = {}, location = {hostname:'leetcode.com'};
        var AbortSignal = {timeout:function(){return {}}};
        var requests = 0, requestedURL = '', credentials = '';
        var fetch = function(url, options) {
            requests++; requestedURL=url; credentials=options.credentials;
            return Promise.resolve({ok:true,json:function(){return Promise.resolve({
                submissions_dump:[{status_display:'Accepted',timestamp:'1001'}]
            })}});
        };
        """)
    let js = leetCodeJS(problem: "two-sum")
    check(context.evaluateScript(js)?.toString(), "pending", "async probe starts pending")
    let result = context.evaluateScript(js)?.toString() ?? ""
    check(leetCodeAccepted(result, since: Date(timeIntervalSince1970: 1000)), true, "collect async accepted result")
    check(context.evaluateScript("requestedURL")?.toString(), "/api/submissions/two-sum/?offset=0&limit=20", "problem-specific endpoint")
    check(context.evaluateScript("credentials")?.toString(), "same-origin", "signed-in request")
    check(context.evaluateScript("requests")?.toInt32(), 1, "throttle repeated polls")
    context.evaluateScript("window={};fetch=function(){return Promise.reject(Error('offline'))}")
    _ = context.evaluateScript(js)
    check(context.evaluateScript(js)?.toString(), "error", "failed request reports error")
    context.evaluateScript("location.hostname='evil.com'")
    check(context.evaluateScript(js)?.toString(), "error", "no probe on other origins")
    check(context.exception?.toString(), nil, "browser script runs without JavaScript errors")
}
