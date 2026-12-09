import SwiftUI
import WidgetKit

// iOS counterpart of android/.../CountdownWidgetProvider.kt.
//
// Flutter (lib/tool/widget_bridge.dart) writes only *data* — the featured
// event's title, emoji, target date, yearly flag and localized label
// templates — into the shared App Group defaults through the home_widget
// plugin. This extension computes "how many days" from the device clock
// every time it renders, so the number is right at 00:00 whether or not the
// app is ever opened again, and the timeline carries an entry per midnight.

private let appGroupId = "group.com.noobclaw.daycount"
private let widgetKind = "CountdownWidget"

/// One day as the widget shows it: title, the count, the word under it.
struct DaySlot {
  let title: String
  let number: String
  let word: String
  let shortDate: String
}

struct CountdownEntry: TimelineEntry {
  let date: Date
  let hasEvent: Bool
  let emptyTitle: String
  let emptyHint: String
  let first: DaySlot?
  let second: DaySlot?

  static let placeholder = CountdownEntry(
    date: Date(), hasEvent: true, emptyTitle: "", emptyHint: "",
    first: DaySlot(title: "Iceland trip", number: "23", word: "days until", shortDate: "31 Dec"),
    second: DaySlot(title: "Design exam", number: "10", word: "days until", shortDate: "18 Dec"))
}

/// The raw values Flutter saved. Missing keys fall back to the empty state.
private struct SharedData {
  let hasEvent: Bool
  let title: String
  let dateIso: String
  let yearly: Bool
  let hasSecond: Bool
  let title2: String
  let dateIso2: String
  let yearly2: Bool
  let zh: Bool
  /// The app language as a locale id ("de", "pt-BR"); empty for en / zh.
  let locale: String
  let wordFuture: String
  let wordFuture1: String
  let wordPast: String
  let wordPast1: String
  let wordToday: String
  let emptyLabel: String
  let emptyDate: String

  static func load() -> SharedData {
    let d = UserDefaults(suiteName: appGroupId)
    func s(_ key: String, _ fallback: String = "") -> String {
      d?.string(forKey: key) ?? fallback
    }
    // Fallbacks only matter before the app has ever pushed data (widget
    // placed before first launch); pick the language from the system then.
    let sysZh = Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") ?? false
    let zh = s("dc_lang", sysZh ? "zh" : "en") == "zh"
    return SharedData(
      hasEvent: s("dc_has_event") == "true",
      title: s("dc_title", zh ? "倒数日" : "Daybird"),
      dateIso: s("dc_date_iso"),
      yearly: s("dc_yearly") == "true",
      hasSecond: s("dc2_has_event") == "true",
      title2: s("dc2_title"),
      dateIso2: s("dc2_date_iso"),
      yearly2: s("dc2_yearly") == "true",
      zh: zh,
      locale: s("dc_locale"),
      wordFuture: s("dc_word_future", zh ? "天后" : "days until"),
      wordFuture1: s("dc_word_future_1", zh ? "天后" : "day until"),
      wordPast: s("dc_word_past", zh ? "天前" : "days since"),
      wordPast1: s("dc_word_past_1", zh ? "天前" : "day since"),
      wordToday: s("dc_word_today", zh ? "今天" : "Today"),
      emptyLabel: s("dc_empty_label", zh ? "还没有添加日子" : "No days yet"),
      emptyDate: s("dc_empty_date", zh ? "打开 App 添加" : "Open the app to add one"))
  }
}

private let isoFormatter: DateFormatter = {
  let f = DateFormatter()
  f.calendar = Calendar(identifier: .gregorian)
  f.locale = Locale(identifier: "en_US_POSIX")
  f.timeZone = TimeZone.current
  f.dateFormat = "yyyy-MM-dd"
  return f
}()

/// Same rule as the Dart model's `nextYearlyOccurrence` and the Kotlin
/// provider: the next occurrence of the anchor's month/day on or after today,
/// clamped to the month's length (29 Feb → 28 Feb in a common year).
private func nextYearly(anchor: Date, today: Date, calendar: Calendar) -> Date {
  let a = calendar.dateComponents([.month, .day], from: anchor)
  func clamp(year: Int) -> Date {
    var c = DateComponents()
    c.year = year
    c.month = a.month
    c.day = 1
    let first = calendar.date(from: c)!
    let length = calendar.range(of: .day, in: .month, for: first)!.count
    c.day = min(a.day ?? 1, length)
    return calendar.date(from: c)!
  }
  // A first occurrence still ahead is the next one (no anniversary yet).
  if anchor > today { return anchor }
  let y = calendar.component(.year, from: today)
  let thisYear = clamp(year: y)
  return thisYear < today ? clamp(year: y + 1) : thisYear
}

private func shortDateText(_ d: Date, zh: Bool, locale: String) -> String {
  let f = DateFormatter()
  f.calendar = Calendar(identifier: .gregorian)
  f.timeZone = TimeZone.current
  if !locale.isEmpty {
    // The app's other languages: the locale's own short day-and-month form.
    f.locale = Locale(identifier: locale)
    f.setLocalizedDateFormatFromTemplate("dMMM")
  } else {
    f.locale = Locale(identifier: zh ? "zh_CN" : "en_GB")
    f.dateFormat = zh ? "M月d日" : "d MMM"
  }
  return f.string(from: d)
}

private func makeSlot(title: String, iso: String, yearly: Bool, data: SharedData,
                      today: Date, calendar: Calendar) -> DaySlot {
  guard let parsed = isoFormatter.date(from: iso) else {
    return DaySlot(title: title, number: "—", word: "", shortDate: "")
  }
  let anchor = calendar.startOfDay(for: parsed)
  let target = yearly ? nextYearly(anchor: anchor, today: today, calendar: calendar) : anchor
  let days = calendar.dateComponents([.day], from: today, to: target).day ?? 0
  let word: String
  switch days {
  case 0: word = ""
  case 1: word = data.wordFuture1
  case -1: word = data.wordPast1
  case let n where n > 0: word = data.wordFuture
  default: word = data.wordPast
  }
  return DaySlot(
    title: title, number: days == 0 ? data.wordToday : String(abs(days)), word: word,
    shortDate: shortDateText(target, zh: data.zh, locale: data.locale))
}

func makeEntry(at now: Date) -> CountdownEntry {
  let data = SharedData.load()
  guard data.hasEvent else {
    return CountdownEntry(
      date: now, hasEvent: false, emptyTitle: data.emptyLabel, emptyHint: data.emptyDate,
      first: nil, second: nil)
  }
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone.current
  let today = calendar.startOfDay(for: now)
  let first = makeSlot(title: data.title, iso: data.dateIso, yearly: data.yearly, data: data,
                       today: today, calendar: calendar)
  let second = data.hasSecond
    ? makeSlot(title: data.title2, iso: data.dateIso2, yearly: data.yearly2, data: data,
               today: today, calendar: calendar)
    : nil
  return CountdownEntry(
    date: now, hasEvent: true, emptyTitle: "", emptyHint: "", first: first, second: second)
}

struct CountdownProvider: TimelineProvider {
  func placeholder(in context: Context) -> CountdownEntry { .placeholder }

  func getSnapshot(in context: Context, completion: @escaping (CountdownEntry) -> Void) {
    completion(context.isPreview ? .placeholder : makeEntry(at: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEntry>) -> Void) {
    // One entry now, then one just after each of the next seven local
    // midnights — the number only changes when the date does.
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone.current
    let now = Date()
    var entries = [makeEntry(at: now)]
    var day = calendar.startOfDay(for: now)
    for _ in 0..<7 {
      guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
      day = next
      entries.append(makeEntry(at: day.addingTimeInterval(5)))
    }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

/// Paper-calendar palette (apps/daycount/design/ui/tokens.md).
private struct Palette {
  let paper: Color
  let ink: Color
  let muted: Color
  let line: Color

  static func of(_ scheme: ColorScheme) -> Palette {
    scheme == .dark
      ? Palette(paper: Color(red: 0.204, green: 0.188, blue: 0.165),
                ink: Color(red: 0.980, green: 0.945, blue: 0.875),
                muted: Color(red: 0.761, green: 0.714, blue: 0.643),
                line: Color(red: 0.333, green: 0.290, blue: 0.251))
      : Palette(paper: Color(red: 1.0, green: 0.984, blue: 0.945),
                ink: Color(red: 0.196, green: 0.180, blue: 0.169),
                muted: Color(red: 0.455, green: 0.412, blue: 0.373),
                line: Color(red: 0.875, green: 0.831, blue: 0.769))
  }
}

private struct VLine: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: r.midX, y: r.minY))
    p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
    return p
  }
}

private struct SlotView: View {
  let slot: DaySlot
  let withDate: Bool
  let pal: Palette

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(slot.title)
        .font(.system(size: 14))
        .foregroundStyle(pal.muted)
        .lineLimit(1)
      Spacer(minLength: 2)
      Text(slot.number)
        .font(.system(size: 52, weight: .regular, design: .monospaced))
        .minimumScaleFactor(0.4)
        .lineLimit(1)
        .foregroundStyle(pal.ink)
      Spacer(minLength: 2)
      Text(withDate && !slot.word.isEmpty ? "\(slot.word) · \(slot.shortDate)" : slot.word)
        .font(.system(size: 14))
        .foregroundStyle(pal.ink)
        .lineLimit(1)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

struct CountdownWidgetEntryView: View {
  var entry: CountdownEntry
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let pal = Palette.of(scheme)
    Group {
      if let first = entry.first {
        if family == .systemMedium {
          HStack(spacing: 16) {
            SlotView(slot: first, withDate: false, pal: pal)
            VLine()
              .stroke(pal.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
              .frame(width: 1)
            if let second = entry.second {
              SlotView(slot: second, withDate: false, pal: pal)
            } else {
              Color.clear.frame(maxWidth: .infinity)
            }
          }
        } else {
          SlotView(slot: first, withDate: true, pal: pal)
        }
      } else {
        VStack(alignment: .leading, spacing: 4) {
          Text(entry.emptyTitle).font(.system(size: 15, weight: .medium)).foregroundStyle(pal.ink)
          Text(entry.emptyHint).font(.system(size: 12)).foregroundStyle(pal.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      }
    }
    .modifier(WidgetBackground(paper: pal.paper))
  }
}

/// iOS 17 requires `containerBackground`; earlier systems paint their own.
private struct WidgetBackground: ViewModifier {
  let paper: Color

  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      content.containerBackground(for: .widget) { paper }
    } else {
      content.padding().background(paper)
    }
  }
}

@main
struct CountdownWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: widgetKind, provider: CountdownProvider()) { entry in
      CountdownWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("倒数日 Daybird")
    .description("最近的日子倒计时 · Countdown to your next big day")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
