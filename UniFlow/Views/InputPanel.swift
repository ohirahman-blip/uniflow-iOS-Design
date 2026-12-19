import SwiftUI

struct DateInput: View {
  let title: String
  @Binding var value: String
  var optional = false
  var minimum = "", maximum = ""
  var body: some View {
    UFInputPanel(
      title: title, value: $value, kind: .date, optional: optional, minimum: minimum,
      maximum: maximum)
  }
}
struct TimeInput: View {
  let title: String
  @Binding var value: String
  var optional = false
  var body: some View { UFInputPanel(title: title, value: $value, kind: .time, optional: optional) }
}
struct UFInputPanel: View {
  enum Kind { case date, time, duration }
  let title: String
  @Binding var value: String
  let kind: Kind
  var optional = false
  var minimum = "", maximum = ""
  @UFState private var draft = ""
  @UFState private var month = Dates.today
  @UFState private var open = false
  @UFState private var wheels = false
  var time: String { WebRules.call("time", date: draft, extra: ["end": .bool(optional)]).string }
  var result: String {
    switch kind {
    case .date: return Dates.validDate(draft) && allowed(draft) ? draft : ""
    case .time: return time
    case .duration: return (1...1440).contains(Int(draft) ?? 0) ? draft : ""
    }
  }
  var display: String {
    switch kind {
    case .date: return value.isEmpty ? "Datum wählen" : Dates.label(value, short: true)
    case .time: return value.isEmpty ? (optional ? "Ohne Endzeit" : "Uhrzeit wählen") : value
    case .duration: return value + " Min."
    }
  }
  var body: some View {
    Button {
      draft = kind == .date && value.isEmpty ? max(minimum, Dates.today) : value
      month =
        String((kind == .date && Dates.validDate(draft) ? draft : Dates.today).prefix(7)) + "-01"
      wheels = false
      open = true
    } label: {
      UFTrigger(title: title, label: display, icon: kind == .date ? "CalendarDays" : "Clock3")
    }
    .buttonStyle(.plain).ufSheet(isPresented: $open, compact: true) {
      VStack(spacing: 12) {
        UFPanelHeading(title: title)
        ScrollView {
          VStack(spacing: 12) {
            switch kind {
            case .date: calendar
            case .duration: duration
            case .time:
              Text("Uhrzeit eingeben")
              TextField("09:30", text: $draft).keyboardType(.numbersAndPunctuation)
                .monospacedDigit()
                .onSubmit { if !result.isEmpty { commit(result) } }
              if time.isEmpty && !draft.isEmpty {
                Text("Bitte gib eine gültige Uhrzeit ein.").foregroundStyle(.red)
              }
              Button(wheels ? "Scrollauswahl ausblenden" : "Scrollauswahl öffnen") {
                draft = time.isEmpty ? "09:00" : time
                wheels.toggle()
              }.buttonStyle(UFButtonStyle())
              if wheels {
                let minutes = Dates.minutes(time.isEmpty ? "09:00" : time)
                HStack {
                  UFWheel(label: "Stunde", count: optional ? 25 : 24, selection: minutes / 60) {
                    hour in
                    draft = Dates.clock(hour * 60 + (hour == 24 ? 0 : minutes % 60))
                  }
                  UFWheel(label: "Minute", count: minutes >= 1440 ? 1 : 60, selection: minutes % 60)
                  { minute in
                    draft = Dates.clock(minutes / 60 * 60 + minute)
                  }
                }
              }
            }
            if optional {
              Button(kind == .date ? "Ohne Datum" : "Ohne Endzeit") { commit("") }.buttonStyle(
                UFButtonStyle())
            }
          }
        }.scrollDismissesKeyboard(.interactively)
        HStack(spacing: 8) {
          Button("Abbrechen") { open = false }.buttonStyle(UFButtonStyle())
          Button {
            commit(result)
          } label: {
            HStack {
              Text("Übernehmen")
              UFIcon("Check", 17)
            }.frame(maxWidth: .infinity)
          }
          .buttonStyle(UFButtonStyle(primary: true)).disabled(result.isEmpty).opacity(
            result.isEmpty ? 0.4 : 1)
        }
      }.padding(.horizontal, 20).padding(.bottom, 18)
    }
  }
  func commit(_ input: String) {
    value = input
    open = false
  }
  func allowed(_ day: String) -> Bool { day >= minimum && (maximum.isEmpty || day <= maximum) }
  func shift(_ n: Int) {
    if let date = Dates.calendar.date(byAdding: .month, value: n, to: Dates.date(month)) {
      month = Dates.iso(date)
    }
  }
  var calendar: some View {
    let count = Dates.calendar.range(of: .day, in: .month, for: Dates.date(month))?.count ?? 0
    return VStack {
      HStack {
        Button {
          shift(-1)
        } label: {
          UFIcon("ChevronLeft", 18).padding(10)
        }.accessibilityLabel("Vorheriger Monat")
        Spacer()
        Text(Dates.date(month), format: .dateTime.month(.wide).year())
        Spacer()
        Button {
          shift(1)
        } label: {
          UFIcon("ChevronRight", 18).padding(10)
        }.accessibilityLabel("Nächster Monat")
      }
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 4)
      {
        ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) {
          Text($0).foregroundStyle(UFTheme.muted)
        }
        ForEach(0..<Dates.weekday(month), id: \.self) { _ in Color.clear.frame(height: 36) }
        ForEach(0..<count, id: \.self) { i in
          let day = Dates.add(month, i)
          Button {
            draft = day
          } label: {
            Text(String(i + 1)).frame(maxWidth: .infinity, minHeight: 36)
              .background(
                day == draft ? UFTheme.text : UFTheme.control,
                in: RoundedRectangle(cornerRadius: 10)
              )
              .foregroundStyle(day == draft ? UFTheme.page : UFTheme.text)
          }.disabled(!allowed(day)).opacity(allowed(day) ? 1 : 0.3)
        }
      }
    }
  }
  var duration: some View {
    VStack(spacing: 14) {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
        ForEach([15, 30, 45, 60, 90, 120, 150, 180, 240], id: \.self) { n in
          Button {
            draft = String(n)
          } label: {
            Text(n % 60 == 0 ? "\(n/60) Std." : "\(n) Min.").frame(
              maxWidth: .infinity, minHeight: 42
            )
            .background(
              draft == String(n) ? UFTheme.hover : UFTheme.control,
              in: RoundedRectangle(cornerRadius: 12))
          }
        }
      }
      HStack {
        Button {
          draft = String(max(5, (Int(draft) ?? 5) - 5))
        } label: {
          UFIcon("Minus", 17).padding()
        }
        TextField("Minuten", text: $draft).keyboardType(.numberPad).multilineTextAlignment(.center)
          .onChange(of: draft) { _, v in draft = String(v.filter(\.isNumber).prefix(4)) }
        Button {
          draft = String(min(1440, (Int(draft) ?? 0) + 5))
        } label: {
          UFIcon("Plus", 17).padding()
        }
      }
    }
  }
}
struct UFWheel: View {
  let label: String, count: Int, selection: Int
  let select: (Int) -> Void
  @UFState private var current: Int?
  var body: some View {
    VStack {
      Text(label).font(UFTheme.font(11))
      ScrollView(.vertical) {
        LazyVStack(spacing: 0) {
          ForEach(0..<count, id: \.self) { i in
            Button {
              withAnimation { current = i }
              select(i)
            } label: {
              Text(String(format: "%02d", i)).font(UFTheme.font(20)).monospacedDigit().frame(
                maxWidth: .infinity
              ).frame(height: 48)
                .foregroundStyle(selection == i ? UFTheme.text : UFTheme.muted)
            }.id(i)
          }
        }.scrollTargetLayout()
      }.contentMargins(.vertical, 96, for: .scrollContent).scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $current, anchor: .center).scrollIndicators(.hidden).frame(height: 240)
        .background { RoundedRectangle(cornerRadius: 12).fill(UFTheme.control).frame(height: 48) }
        .onAppear { current = selection }.onChange(of: selection) { _, v in current = v }
        .task(id: current) {
          guard let i = current, i != selection else { return }
          do {
            try await Task.sleep(for: .milliseconds(115))
            if i < count { select(i) }
          } catch {}
        }
    }
  }
}
