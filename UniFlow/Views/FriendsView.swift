import SwiftUI

struct FriendsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var friends: [Record] = []
  @UFState private var requests: [Record] = []
  @UFState private var settings: JSONValue = .object([
    "enabled": .bool(false), "share_full_day": .bool(false),
  ])
  @UFState private var email = ""
  @UFState private var alias = ""
  @UFState private var adding = false
  @UFState private var busy = false
  @UFState private var rename: Record?
  @UFState private var newName = ""
  @UFState private var removing: Record?
  @UFState private var loading = true
  @UFState private var now = Date()
  var remaining: Int {
    let raw = settings.string("paused_until")
    let parser = ISO8601DateFormatter()
    let normal = parser.date(from: raw)
    parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return max(0, Int((normal ?? parser.date(from: raw) ?? now).timeIntervalSince(now)))
  }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        UFPageHeading(title: "Freunde")
        if store.localMode {
          EmptyState(
            title: "Freunde brauchen eine Anmeldung",
            detail: "Melde dich mit deinem UniFlow-Konto an.", icon: "person.2")
        } else {
          VStack(alignment: .leading, spacing: 14) {
            HStack {
              VStack(alignment: .leading, spacing: 5) {
                Text("Mein heutiger Plan").font(UFTheme.font(14, .semibold))
                Text(
                  remaining > 0
                    ? String(
                      format: "Pausiert · %02d:%02d:%02d", remaining / 3600, remaining / 60 % 60,
                      remaining % 60)
                    : settings.bool("enabled") ? "Für Freunde sichtbar" : "Nicht sichtbar"
                ).font(
                  UFTheme.font(11)
                ).foregroundStyle(UFTheme.muted)
              }
              Spacer()
              Toggle(
                "Sichtbar",
                isOn: Binding(
                  get: { settings.bool("enabled") && remaining == 0 },
                  set: { value in
                    var s = settings
                    s["enabled"] = .bool(value)
                    s["paused_until"] = .null
                    update(s)
                  })
              ).labelsHidden().tint(UFTheme.muted)
            }
            Button(
              remaining == 0 ? "2 Std. pausieren" : "Wieder einschalten"
            ) {
              var s = settings
              s["paused_until"] =
                remaining == 0
                ? .string(ISO8601DateFormatter().string(from: Date().addingTimeInterval(7200)))
                : .null
              update(s)
            }.buttonStyle(UFButtonStyle())
            Toggle(
              "Ganzen Tagesplan freigeben",
              isOn: Binding(
                get: { settings.bool("share_full_day") },
                set: { value in
                  var s = settings
                  s["share_full_day"] = .bool(value)
                  update(s)
                })
            ).font(UFTheme.font(12)).tint(UFTheme.muted)
          }.ufCard(radius: 22, padding: 18).disabled(busy)
          Button {
            adding = true
          } label: {
            HStack(spacing: 12) {
              UFIcon("plus", 17)
              VStack(alignment: .leading, spacing: 4) {
                Text("Freund hinzufügen").font(UFTheme.font(13, .semibold))
                Text("Mit der E-Mail des UniFlow-Kontos").font(UFTheme.font(11)).foregroundStyle(
                  UFTheme.muted)
              }
              Spacer()
            }.ufCard(radius: 18, padding: 16)
          }.buttonStyle(.plain)
          if !requests.isEmpty {
            UFSectionHeading("Anfragen", icon: "envelope") {}
            ForEach(requests) { request in
              HStack {
                Text(request.s("email")).font(UFTheme.font(12))
                Spacer()
                if request.s("direction") == "incoming" {
                  Button("Annehmen") {
                    perform {
                      _ = try await store.client.rpc(
                        "uniflow_accept_friend",
                        [
                          "p_requester": request["requester_id"],
                          "p_alias": .string(
                            request.s("email").components(separatedBy: "@").first ?? "Freund"),
                        ])
                    }
                  }.buttonStyle(UFButtonStyle())
                } else {
                  Text("Wartet").font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
                }
              }.ufCard(radius: 18, padding: 14)
            }
          }
          UFSectionHeading("Deine Freunde", icon: "person.2") {
            Button {
              Task { await refresh() }
            } label: {
              UFIcon("arrow.clockwise", 16)
            }.buttonStyle(.plain)
          }
          if loading {
            UFSkeleton()
            UFSkeleton()
          }
          ForEach(friends) { friend in friendCard(friend) }
          if !loading && friends.isEmpty {
            Text("Noch niemand hier. Füge oben deinen ersten Freund hinzu.").font(UFTheme.font(12))
              .foregroundStyle(UFTheme.muted).padding(.vertical, 12)
          }
        }
      }.frame(maxWidth: 760, alignment: .leading).padding(.horizontal, 18).padding(
        .top, UFTheme.pageTop + 18
      ).padding(.bottom, 24).frame(maxWidth: .infinity)
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar).refreshable { await refresh() }
      .task {
        guard store.signedIn else { return }
        await refresh()
        loading = false
        while !Task.isCancelled {
          try? await Task.sleep(for: .seconds(45))
          if Task.isCancelled { break }
          await refresh(reportError: false)
        }
      }
      .toggleStyle(UFSwitch())
      .task(id: settings.string("paused_until")) {
        now = Date()
        while remaining > 0 && !Task.isCancelled {
          do {
            try await Task.sleep(for: .seconds(1))
            now = Date()
          } catch { return }
        }
      }
      .ufSheet(isPresented: $adding) {
        NavigationStack {
          UFForm {
            TextField("E-Mail", text: $email).keyboardType(.emailAddress)
              .textInputAutocapitalization(.never)
            TextField("Name für dich", text: $alias)
            Button("Anfrage senden") {
              perform {
                _ = try await store.client.rpc(
                  "uniflow_add_friend",
                  [
                    "p_email": .string(
                      email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()),
                    "p_alias": .string(alias),
                  ])
                adding = false
                email = ""
                alias = ""
              }
            }.disabled(
              !email.contains("@") || alias.trimmingCharacters(in: .whitespaces).isEmpty || busy)
          }.safeAreaInset(edge: .top) {
            UFPanelHeading(title: "Freund hinzufügen").padding(.horizontal, 20)
          }.toolbar(.hidden, for: .navigationBar)
        }
      }
      .ufSheet(item: $rename) { friend in
        VStack(alignment: .leading, spacing: 14) {
          UFPanelHeading(title: "Freund umbenennen")
          TextField("Name", text: $newName)
          Button("Speichern") {
            if let friend = rename {
              perform {
                _ = try await store.client.rpc(
                  "uniflow_rename_friend",
                  ["p_friend": friend["friend_id"], "p_alias": .string(newName)])
              }
            }
            rename = nil
          }
          Button("Abbrechen", role: .cancel) { rename = nil }
        }.padding(20)
      }
      .ufConfirmation(
        "Freund entfernen?",
        isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
        titleVisibility: .visible
      ) {
        Button("Entfernen", role: .destructive) {
          if let friend = removing {
            perform {
              _ = try await store.client.rpc(
                "uniflow_remove_friend", ["p_friend": friend["friend_id"]])
            }
          }
          removing = nil
        }
      }
  }
  func friendCard(_ friend: Record) -> some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack(alignment: .top, spacing: 12) {
        Text(String(friend.s("alias").prefix(1)).uppercased()).font(UFTheme.font(18, .semibold))
          .frame(width: 42, height: 42).background(UFTheme.strong, in: Circle())
        VStack(alignment: .leading, spacing: 4) {
          Text(friend.s("alias")).font(UFTheme.font(15, .semibold))
          Text(friend.s("email")).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
          Text(friend.s("university")).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
        Button {
          rename = friend
          newName = friend.s("alias")
        } label: {
          UFIcon("pencil", 14)
        }.buttonStyle(.plain)
        Button {
          removing = friend
        } label: {
          UFIcon("trash", 14)
        }.buttonStyle(.plain)
      }
      if friend.b("available") {
        VStack(alignment: .leading, spacing: 8) {
          Text(friend["current_event"] == .null ? "HEUTE" : "JETZT").font(
            UFTheme.font(10, .semibold)
          ).foregroundStyle(UFTheme.muted)
          if friend["current_event"] == .null {
            Text("Gerade keine Veranstaltung").font(UFTheme.font(15, .semibold))
          } else {
            friendEvent(friend["current_event"], current: true)
          }
        }.ufCard(radius: 16, padding: 14).background(
          UFTheme.strong, in: RoundedRectangle(cornerRadius: 16))
        VStack(alignment: .leading, spacing: 12) {
          ForEach(Array(friend["day_events"].array.enumerated()), id: \.offset) { _, event in
            friendEvent(event)
          }
        }
      } else {
        HStack(spacing: 10) {
          UFIcon("eye.slash", 18)
          Text("Plan gerade verborgen").font(UFTheme.font(12))
        }.foregroundStyle(UFTheme.muted).ufCard(radius: 16, padding: 16)
      }
    }.ufCard(radius: 22, padding: 18)
  }
  func friendEvent(_ e: JSONValue, current: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text((current ? "Jetzt: " : "") + e.string("title")).font(.subheadline.bold())
      Text(e.string("from") + "–" + e.string("to") + " · " + e.string("room")).font(
        UFTheme.font(11))
      if e.bool("attending") { Text("Ist da").font(UFTheme.font(11)).foregroundStyle(.green) }
    }.padding(.vertical, 4)
  }
  func refresh(reportError: Bool = true) async {
    guard store.signedIn else { return }
    do {
      let own = try await store.client.select(
        "friend_shares", query: [URLQueryItem(name: "user_id", value: "eq." + store.client.userID)])
      if let s = own.first { settings = s.raw }
      let result: JSONValue
      do { result = try await store.client.rpc("uniflow_friend_feed_v2") } catch {
        result = try await store.client.rpc("uniflow_friend_feed")
      }
      friends = result.array.map { Record(raw: $0) }
      let rr = try await store.client.rpc("uniflow_friend_requests")
      requests = rr.array.map { v in
        var v = v
        v["id"] = .string(v.string("requester_id") + v.string("direction"))
        return Record(raw: v)
      }
      if settings.bool("enabled"),
        settings.string("paused_until").isEmpty || settings.string("paused_until") <= Dates.now
      {
        try await publish()
      }
    } catch { if reportError { store.error = error.localizedDescription } }
  }
  func update(_ next: JSONValue) {
    perform {
      try await store.client.upsert(
        "friend_shares",
        fields: [
          "user_id": .string(store.client.userID), "enabled": next["enabled"],
          "share_full_day": next["share_full_day"], "paused_until": next["paused_until"],
          "updated_at": .string(Dates.now),
        ])
      settings = next
    }
  }
  func publish() async throws {
    let w = store.workspace
    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    let now = (c.hour ?? 0) * 60 + (c.minute ?? 0)
    let occurrences = CalendarEngine.on(Dates.today, workspace: w)
    func event(_ item: Occurrence) -> JSONValue {
      .object([
        "title": .string(w.module(item.offering.s("moduleId")).name + " · " + item.offering.name),
        "from": .string(item.from), "to": .string(item.to),
        "room": .string(item.offering.s("room")),
        "attending": .bool(
          w.records("learningCheckins").first { $0.id == item.lessonKey }?.b("attended") == true),
      ])
    }
    let current = occurrences.first { Dates.minutes($0.from) <= now && now < Dates.minutes($0.to) }
    try await store.client.upsert(
      "friend_shares",
      fields: [
        "user_id": .string(store.client.userID),
        "university": .string(w.degree?.s("university") ?? ""),
        "current_event": current.map(event) ?? .null, "day_events": .array(occurrences.map(event)),
        "updated_at": .string(Dates.now),
      ])
  }
  func perform(_ action: @escaping @MainActor () async throws -> Void) {
    guard !busy else { return }
    busy = true
    Task {
      do {
        try await action()
        await refresh()
      } catch { store.error = error.localizedDescription }
      busy = false
    }
  }
}
