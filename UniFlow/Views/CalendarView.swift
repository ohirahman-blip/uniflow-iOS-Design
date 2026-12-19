import SwiftUI

struct CalendarView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var anchor = Dates.today
  @UFState private var mode = 7
  @UFState private var month = false
  @UFState private var focus = ""
  @UFState private var showAlternatives = false
  @UFState private var editor: EditorRequest?
  @UFState private var selected: Occurrence?
  @UFState private var adding=false
  @UFState private var filtering=false
  var modeKey:String {"uniflow-calendar-view-"+store.client.userID}
  func page(_ shift:Int)->[String] {
    let end=max(Int(store.workspace["weekEndDay"].number),Dates.weekday(Dates.today),4)
    let extra:[String:JSONValue]=["mode":.string(mode==7 ? "week":mode==2 ? "two":"day"),"shift":.number(Double(shift)),"end":.number(Double(end))]
    let result=WebRules.call("days",date:anchor,extra:extra).array.map(\.string)
    return result.isEmpty ? [anchor]:result
  }
  var days:[String]{page(0)}
  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 10) {
        HStack(spacing: 8) {
          HStack(spacing: 0) {
            ForEach([(1, "Tag"), (2, "2 Tage"), (7, "Woche")], id: \.0) { value, title in
              Button {
                withAnimation(UFTheme.ease) { mode = value }
              } label: {
                Text(title).font(UFTheme.font(11)).frame(minWidth: 42, minHeight: 34).padding(
                  .horizontal, 4
                ).background(mode == value ? UFTheme.hover : .clear, in: Capsule()).foregroundStyle(
                  mode == value ? UFTheme.text : UFTheme.muted)
              }.buttonStyle(.plain)
            }
          }.padding(3).background(UFTheme.strong, in: Capsule())
          Spacer(minLength: 0)
          Button("Heute") { withAnimation(UFTheme.ease) { anchor = Dates.today } }.font(
            UFTheme.font(12)
          ).buttonStyle(.plain)
          Button {adding=true} label:{UFIcon("Plus",18).frame(width:36,height:36)}.accessibilityLabel("Hinzufügen")
          Button {filtering=true} label:{UFIcon("ListFilter",17).frame(width:30,height:36)}.accessibilityLabel("Filtern")
        }
        UFCalendarStrip(anchor: $anchor, expanded: $month)
        Button {
          withAnimation(UFTheme.ease) { month.toggle() }
        } label: {
          Capsule().fill(UFTheme.muted.opacity(0.45)).frame(width: 34, height: 3).frame(
            maxWidth: .infinity
          ).frame(height: 18)
        }.buttonStyle(.plain).accessibilityLabel(month ? "Monat einklappen" : "Monat aufklappen")
      }.padding(.horizontal, 14).padding(.top, UFTheme.pageTop).background(UFTheme.page)
      CalendarTimeline(days:days,focus:focus,showAlternatives:showAlternatives,onSelect:{selected=$0},shift:{n in
        let date=page(n)[0];withAnimation(UFTheme.ease){anchor=date}
      },create:{day,minute in add(.offering,day:day,minute:minute)})
    }.background(UFTheme.page).toolbar(.hidden,for:.navigationBar)
      .ufSheet(isPresented:$adding,compact:true){
        VStack(alignment:.leading,spacing:12){
          UFPanelHeading(title:"Neu hinzufügen")
          ForEach(["Veranstaltung","Prüfung","Hausaufgabe","Aufgabe"],id:\.self){name in
            Button {adding=false;queued=name} label:{HStack{Text(name);Spacer();UFIcon("ArrowRight",17)}}.buttonStyle(UFButtonStyle())
          }
        }.padding(20)
      }
      .task(id:queued) {
        guard let name=queued else{return}
        try? await Task.sleep(for:.milliseconds(350))
        add(name=="Veranstaltung" ? .offering:name=="Aufgabe" ? .task:.assessment,homework:name=="Hausaufgabe")
        queued=nil
      }
      .ufSheet(isPresented:$filtering,compact:true){
        VStack(alignment:.leading,spacing:12){
          UFPanelHeading(title:"Stundenplan")
          UFChoice("Modul",selection:$focus,options:[("","Alle Module")]+store.workspace.modules.map{($0.id,$0.name)})
          Toggle("Alternativen anzeigen",isOn:$showAlternatives)
          UFChoice("Semester",selection:Binding(get:{store.workspace.activeSemesterID},set:{store.setValue("activeSemesterId",.string($0))}),options:store.workspace.records("semesters").filter{$0.s("degreeId")==store.workspace.activeDegreeID}.map{($0.id,$0.name)})
        }.padding(20)
      }
      .onChange(of:mode){_,n in UserDefaults.standard.set(n,forKey:modeKey)}
      .ufSheet(item: $editor) { RecordEditorView($0) }
      .ufSheet(item: $selected) { item in NavigationStack { EventDetailView(item: item) } }
      .onAppear {
        let saved=UserDefaults.standard.integer(forKey:modeKey);if [1,2,7].contains(saved){mode=saved}
        showAlternatives = store.workspace["calendarPreferences"].bool("showAlternatives")
      }
      .onChange(of: showAlternatives) { _, value in
        store.edit { $0["calendarPreferences"]["showAlternatives"] = .bool(value) }
      }
  }
  @UFState private var queued:String?
  func add(_ kind: EditorKind,day:String?=nil,minute:Int?=nil,homework:Bool=false) {
    var draft = RecordDefaults.make(kind, store.workspace)
    let anchor=day ?? self.anchor
    draft[kind == .task ? "dueDate":"date"] = .string(anchor)
    if homework {draft["type"] = .string("homework")}
    if let minute {draft["from"] = .string(Dates.clock(minute));draft["to"] = .string(Dates.clock(min(1440,minute+120)))}
    if !focus.isEmpty {draft["moduleId"] = .string(focus)}
    if draft.s("endDate") < anchor { draft["endDate"] = .string(anchor) }
    editor = EditorRequest(kind, draft)
  }
}
struct UFCalendarStrip: View {
  @EnvironmentObject var store:AppStore
  @Binding var anchor: String
  @Binding var expanded: Bool
  var dates: [String] {
    if !expanded { return (0..<7).map { Dates.add(Dates.monday(anchor), $0) } }
    let first = String(anchor.prefix(7)) + "-01"
    let start = Dates.monday(first)
    let cal = Dates.calendar
    let count = cal.range(of: .day, in: .month, for: Dates.date(first))!.count
    let rows = Int(ceil(Double(Dates.weekday(first) + count) / 7))
    return (0..<(rows * 7)).map { Dates.add(start, $0) }
  }
  var monthLabel: String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "de_DE")
    f.dateFormat = "MMM"
    return f.string(from: Dates.date(anchor))
  }
  var body: some View {
    HStack(alignment: .top, spacing: 5) {
      VStack(alignment: .leading, spacing: 4) {
        Text(monthLabel).font(UFTheme.font(13, .semibold))
        Text(String(anchor.prefix(4))).font(UFTheme.font(10)).foregroundStyle(UFTheme.muted)
      }.frame(width: 42, alignment: .leading).padding(.top, 4).onTapGesture {
        withAnimation(UFTheme.ease) { expanded.toggle() }
      }
      VStack(spacing: 0) {
        HStack(spacing: 0) {
          ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) {
            Text($0).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted).frame(
              maxWidth: .infinity)
          }
        }.frame(height: 22)
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0
        ) {
          ForEach(dates, id: \.self) { day in
            Button {
              withAnimation(UFTheme.ease) { anchor = day }
            } label: {
              Text(String(Int(day.suffix(2)) ?? 1)).font(
                UFTheme.font(13, day == anchor ? .bold : .medium)
              ).frame(width: 34, height: 34).background(
                day == anchor ? Color(hex: "#cccccc") : day == Dates.today ? UFTheme.hover : .clear,
                in: Circle()
              ).foregroundStyle(
                day == anchor
                  ? Color(hex: "#353535")
                  : UFTheme.text.opacity(day.prefix(7) == anchor.prefix(7) ? 1 : 0.45)
              ).overlay(alignment:.bottom){
                if store.workspace.records("assessments").contains(where:{$0.s("date")==day && $0.s("type")=="exam" && CalendarEngine.selected($0,all:store.workspace.records("assessments"))}) {
                  Circle().fill(Color.orange).frame(width:5,height:5).offset(y:6)
                }
              }.frame(maxWidth: .infinity).frame(height: 52, alignment: .top)
            }.buttonStyle(.plain)
          }
        }
      }
    }.gesture(
      DragGesture(minimumDistance: 40).onEnded { value in
        guard abs(value.translation.width) > abs(value.translation.height) * 2 else { return }
        withAnimation(UFTheme.ease) {
          if expanded {
            let d = Dates.calendar.date(
              byAdding: .month, value: value.translation.width < 0 ? 1 : -1, to: Dates.date(anchor))!
            anchor = Dates.iso(d)
          } else {
            anchor = Dates.add(anchor, value.translation.width < 0 ? 7 : -7)
          }
        }
      })
  }
}
struct CalendarTimeline: View {
  @EnvironmentObject var store:AppStore
  @Environment(\.accessibilityReduceMotion) var reduce
  var days:[String],focus:String,showAlternatives:Bool
  var onSelect:(Occurrence)->Void
  var shift:(Int)->Void
  var create:(String,Int)->Void
  @UFState private var expanded:Occurrence?
  @UFState private var candidate:Occurrence?
  @UFState private var detail:Record?
  @UFState private var feedback:Occurrence?
  @UFState private var action:Occurrence?
  @UFState private var pendingMove:Occurrence?
  @UFState private var future=false
  @UFState private var both=false
  @UFState private var undo:[Record]?
  @UFState private var revision:JSONValue = .null
  @UFState private var translation:CGSize = .zero
  @UFState private var dragging:String?
  @UFState private var height:CGFloat=180
  var scale:CGFloat {days.count>2 ? 41:57}
  var cut:CGFloat {guard let item=expanded else{return 24*scale};return CGFloat(Dates.minutes(item.to))*scale/60}
  var gap:CGFloat { expanded==nil ? 0:height+16 }
  func y(_ minutes:Int)->CGFloat {
    let v=CGFloat(minutes)/60*scale
    return v+(v>=cut-0.01 ? gap:0)
  }
  var body:some View {
    GeometryReader { geo in
      let width=(geo.size.width-46)/CGFloat(max(1,days.count))
      ScrollViewReader { reader in
        ScrollView(.vertical) {
          ZStack(alignment:.topLeading){
            ForEach(0..<12,id:\.self){ slot in
              HStack(spacing:4){
                Text(Dates.clock(slot*120)).monospacedDigit().font(UFTheme.font(10)).foregroundStyle(UFTheme.muted).frame(width:42)
                Rectangle().fill(UFTheme.controlLine).frame(height:0.5)
              }.offset(y:y(slot*120)).id(slot)
            }
            HStack(spacing:0){
              Color.clear.frame(width:46)
              ForEach(days,id:\.self){day in
                column(day,width:width)
              }
            }
            UFScrollMemory(key:"plan-offset-"+store.client.userID+"-"+String(days.count),initial:scale*7).frame(width:0,height:0)
            if days.contains(Dates.today) {
              TimelineView(.periodic(from:.now,by:60)){ tick in
                let minutes=Calendar.current.component(.hour,from:tick.date)*60+Calendar.current.component(.minute,from:tick.date)
                Rectangle().fill(Color(hex:"#ff6259")).frame(height:1).overlay(alignment:.leading){Circle().fill(Color(hex:"#ff6259")).frame(width:6,height:6)}.offset(y:y(minutes))
              }.allowsHitTesting(false)
            }
            if let item=expanded {
              expansion(item).background{ GeometryReader { m in
                Color.clear.onChange(of:m.size.height,initial:true){_,v in height=v}
              }}.padding(.horizontal,10).frame(width:geo.size.width).offset(y:cut+8).id("wallet").transition(.opacity.combined(with:.scale(scale:0.98,anchor:.top)))
            }
          }.frame(width:geo.size.width,height:scale*24+gap+14,alignment:.topLeading).padding(.top,6)
          .animation(reduce ? nil:UFTheme.ease,value:gap)
        }
        .background(UFTheme.page)
        .onChange(of:expanded?.id){_,id in
          if id != nil {
            Task { @MainActor in
              try? await Task.sleep(for:.milliseconds(160))
              if expanded?.id==id {withAnimation(reduce ? nil:UFTheme.ease){reader.scrollTo("wallet",anchor:.center)}}
            }
          }
        }
        .onChange(of:days){_,_ in expanded=nil }
        .onChange(of:focus){_,_ in expanded=nil }
        .onChange(of:store.workspace["lastUpdate"]){_,_ in expanded=nil }

        .simultaneousGesture(DragGesture(minimumDistance:25).onEnded{v in
          guard dragging==nil,pendingMove==nil,abs(v.translation.width)>max(45,abs(v.translation.height)*1.5) else{return}
          shift(v.translation.width<0 ? 1:-1)
        })
      }
    }
    .overlay(alignment:.bottom){
      if let undo,revision==store.workspace["lastUpdate"] {
        HStack{
          Text("Termin geändert");Spacer()
          Button("Rückgängig"){store.edit{$0.set("offerings",undo)};self.undo=nil}
        }.ufCard(radius:16,padding:14).padding(10).task(id:revision){
          do{try await Task.sleep(for:.seconds(5));self.undo=nil}catch{}
        }
      }
    }
    .ufSheet(item:$detail){a in NavigationStack{AssessmentDetailView(id:a.id)}}
    .ufSheet(item:$feedback){item in NavigationStack{LessonFeedbackView(item:item)}}
    .ufSheet(item:$candidate){alt in
      VStack(alignment:.leading,spacing:16){
        UFPanelHeading(title:"Gruppe auswählen")
        EventRow(item:alt)
        UFChoice("Auswahl",selection:$both,options:[(false,"Ersetzen"),(true,"Beide behalten")])
        scope
        Button("Übernehmen"){
          if let item=expanded {change{CalendarEngine.choose(&$0,main:item,alternative:alt,future:future,keepBoth:both)}}
          candidate=nil
        }.buttonStyle(UFButtonStyle(primary:true))
      }.padding(20)
    }
    .ufSheet(item:$pendingMove){item in
      VStack(alignment:.leading,spacing:16){
        UFPanelHeading(title:"Termin verschieben")
        Text(Dates.label(item.date)+" · "+item.range)
        scope
        Button("Verschieben"){
          if let source=expanded {change{CalendarEngine.change(&$0,item:source,date:item.date,from:item.from,to:item.unknownEnd ? "":item.to,future:future)}}
          pendingMove=nil
        }.buttonStyle(UFButtonStyle(primary:true))
      }.padding(20)
    }
    .ufSheet(item:$action){item in
      VStack(alignment:.leading,spacing:14){
        UFPanelHeading(title:item.offering.name)
        scope
        if item.offering["overrides"][item.origin].string("scope")=="single" {
          Button("Einmalige Auswahl zurücknehmen"){change{CalendarEngine.apply(&$0,item,"undo")};action=nil}.buttonStyle(UFButtonStyle())
        }
        Button(item.cancelled ? "Termin wiederherstellen":"Termin ausfallen lassen"){
          change{CalendarEngine.change(&$0,item:item,cancel:!item.cancelled,future:future)};action=nil
        }.buttonStyle(UFButtonStyle())
        Button(item.inPlan ? "Besuch aussetzen":"Wieder in den Plan aufnehmen"){
          change{CalendarEngine.change(&$0,item:item,selected:!item.inPlan,future:future)};action=nil
        }.buttonStyle(UFButtonStyle())
      }.padding(20)
    }
  }
  var scope:some View {UFChoice("Umfang",selection:$future,options:[(false,"Nur diesen Termin"),(true,"Ab diesem Termin")])}
  func change(_ edit:(inout Workspace)->Void){
    undo=store.workspace.records("offerings");store.edit(edit);revision=store.workspace["lastUpdate"];expanded=nil
  }
  func column(_ day:String,width:CGFloat)->some View {
    let items=CalendarEngine.on(day,workspace:store.workspace,all:showAlternatives,cancelled:true).filter{focus.isEmpty || $0.offering.s("moduleId")==focus}
    let lanes=CalendarLanes.arrange(items)
    return ZStack(alignment:.topLeading) {
      Rectangle().fill(UFTheme.line).frame(width:0.5)
      ForEach(0..<12,id:\.self){i in
        Color.clear.frame(width:width,height:scale*2).contentShape(Rectangle()).offset(y:y(i*120))
          .onTapGesture{if expanded != nil {expanded=nil}else{create(day,i*120)}}
      }
      ForEach(lanes){lane in
        let item=lane.item
        let laneWidth=(width-4)/CGFloat(lane.count)
        let h=max(15,CGFloat(Dates.minutes(item.to)-Dates.minutes(item.from))*scale/60-3)
        let active=dragging==item.id
        course(item,compact:days.count>2 || lane.count>1)
          .frame(width:max(1,laneWidth-3),height:h,alignment:.topLeading)
          .background(UFTheme.adaptive("#171719","#f0f0f2"),in:RoundedRectangle(cornerRadius:12))
          .clipShape(RoundedRectangle(cornerRadius:12)).contentShape(Rectangle())
          .opacity(item.cancelled ? 0.4:item.inPlan ? 1:0.45)
          .overlay{ if expanded?.id==item.id { RoundedRectangle(cornerRadius:12).stroke(UFTheme.muted) } }
          .offset(x:CGFloat(lane.lane)*laneWidth+3,y:y(Dates.minutes(item.from)))
          .offset(active ? translation:.zero).zIndex(active ? 3:1)
          .onTapGesture { withAnimation(reduce ? nil:UFTheme.ease){expanded=expanded?.id==item.id ? nil:item} }
          .simultaneousGesture(move(item,width:width))
      }
      ForEach(Array(assessments(day).enumerated()),id:\.element.id){i,a in
        Button {detail=a} label:{
          Text(a.s("title")).font(UFTheme.font(10)).lineLimit(2).padding(3).frame(width:width-3).background(UFTheme.control,in:RoundedRectangle(cornerRadius:8)).foregroundStyle(.orange)
        }.offset(y:y(a.s("from").isEmpty ? 480:Dates.minutes(a.s("from")))+CGFloat(i)*20).zIndex(2)
      }
    }.frame(width:width,height:scale*24+gap,alignment:.topLeading)
  }
  func move(_ item:Occurrence,width:CGFloat)->some Gesture {
    LongPressGesture(minimumDuration:0.38).sequenced(before:DragGesture(minimumDistance:0)).onChanged{phase in
      if case .second(true,let drag)=phase{dragging=item.id;translation=drag?.translation ?? .zero}
    }.onEnded{phase in
      defer{dragging=nil;translation = .zero}
      guard case .second(true,let v)=phase else{return}
      future=false
      guard let v,hypot(v.translation.width,v.translation.height)>10 else{action=item;return}
      let i=days.firstIndex(of:item.date) ?? 0
      let index=max(0,min(days.count-1,i+Int((v.translation.width/width).rounded())))
      let length=Dates.minutes(item.to)-Dates.minutes(item.from)
      let start=max(0,min(1440-max(1,length),Dates.minutes(item.from)+Int((v.translation.height*4/scale).rounded())*15))
      var next=item;next.date=days[index];next.from=Dates.clock(start);next.to=Dates.clock(start+length)
      expanded=item;pendingMove=next
    }
  }
  func course(_ item:Occurrence,compact:Bool)->some View{
    let module=store.workspace.module(item.offering.s("moduleId"))
    return VStack(alignment:.leading,spacing:3){
      Text(item.offering.name).lineLimit(2).strikethrough(item.cancelled)
      Text(item.range).font(UFTheme.font(10)).lineLimit(1)
      if !item.offering.s("room").isEmpty {Text(item.offering.s("room")).lineLimit(1)}
      if item.cancelled{Text("Entfällt")}
    }.font(UFTheme.font(compact ? 10:12)).foregroundStyle(Color(hex:module.s("color")))
      .padding(compact ? 5:8).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
  }
  func expansion(_ item:Occurrence)->some View{
    let alternatives=CalendarEngine.alternatives(item,workspace:store.workspace)
    return VStack(alignment:.leading,spacing:10){
      HStack{
        EventRow(item:item)
        Spacer()
        Button{onSelect(item)}label:{UFIcon("Settings2",17).padding(8)}.accessibilityLabel("Bearbeiten")
        Button{expanded=nil}label:{UFIcon("X",17).padding(8)}.accessibilityLabel("Schließen")
      }
      HStack{
        Button("Terminaktionen"){future=false;action=item}.buttonStyle(UFButtonStyle())
        if !item.offering.s("moduleId").isEmpty && item.date<=Dates.today && item.offering.s("category") != "Freies Lernen"{
          Button("Check-in"){feedback=item}.buttonStyle(UFButtonStyle())
        }
      }
      if !alternatives.isEmpty {
        Text("Alternativen").font(UFTheme.font(14))
        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8){
          ForEach(alternatives){alt in
            Button{candidate=alt;future=false;both=false}label:{
              VStack(alignment:.leading,spacing:6){
                Text(alt.offering.name).lineLimit(2)
                Text(Dates.label(alt.date,short:true)).font(UFTheme.font(11))
                Text(alt.range).font(UFTheme.font(11))
                Text(alt.offering.s("room")).lineLimit(1)
              }.padding(10).frame(maxWidth:.infinity,alignment:.leading).background(UFTheme.control,in:RoundedRectangle(cornerRadius:14))
            }.buttonStyle(.plain)
          }
        }
      }
    }.ufCard(radius:18,padding:12)
  }
  func assessments(_ day:String)->[Record]{
    let rows=store.workspace.records("assessments")
    return rows.filter{$0.s("date")==day && (focus.isEmpty || $0.s("moduleId")==focus) && CalendarEngine.selected($0,all:rows)}
  }
}


struct UFScrollMemory:UIViewRepresentable {
  let key:String, initial:CGFloat
  final class Marker:UIView {
    weak var scroll:UIScrollView?
    var key=""
    func save(){
      if let scroll,!key.isEmpty {UserDefaults.standard.set(max(0,scroll.contentOffset.y),forKey:key)}
    }
  }
  func makeUIView(context:Context)->Marker {Marker()}
  func updateUIView(_ ui:Marker,context:Context){
    guard key != ui.key else{return}
    ui.save();ui.key=key
    DispatchQueue.main.async {
      var parent=ui.superview
      while let view=parent,!(view is UIScrollView){parent=view.superview}
      guard let scroll=parent as? UIScrollView,ui.key==key else{return}
      ui.scroll=scroll
      let y=UserDefaults.standard.object(forKey:key) as? Double ?? initial
      scroll.setContentOffset(CGPoint(x:0,y:min(y,max(0,scroll.contentSize.height-scroll.bounds.height))),animated:false)
    }
  }
  static func dismantleUIView(_ ui:Marker,coordinator:()){ui.save()}
}
