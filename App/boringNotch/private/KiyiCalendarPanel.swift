import SwiftUI
import Defaults

@MainActor struct KiyiCalendarPanel:View {
    @ObservedObject var model:KiyiCalendarStore
    init() {self.model = .shared}
    init(model:KiyiCalendarStore) {self.model=model}
    @Default(.kiyiLanguage) private var language
    private var locale:Locale {Locale(identifier:language)}
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Label(KiyiL("Takvim"),systemImage:"calendar").font(.system(size:19,weight:.semibold))
                Spacer()
                if model.authorized {
                    Picker(KiyiL("Takvim seç"),selection:$model.filter) {
                        Text(KiyiL("Tüm takvimler")).tag("all")
                        ForEach(model.calendars) {Text($0.title).tag($0.id)}
                    }.labelsHidden().frame(maxWidth:200)
                    Button {model.reload()} label:{Image(systemName:"arrow.clockwise")}.help(KiyiL("Yenile"))
                    Button {KiyiCalendarEditor.shared.show(model:model,event:nil)} label:{Label(KiyiL("Etkinlik ekle"),systemImage:"plus")}
                        .disabled(!model.calendars.contains{$0.writable})
                }
            }
            if model.authorized {
                GeometryReader {geometry in
                    if geometry.size.width>=580 {
                        HStack(alignment:.top,spacing:20) {month.frame(width:270);Divider();agenda.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)}
                    } else {
                        ScrollView {VStack(alignment:.leading,spacing:18) {month;Divider();agenda.frame(minHeight:170)}}
                    }
                }
            } else {
                VStack(spacing:14) {
                    Image(systemName:"calendar.badge.exclamationmark").font(.system(size:34)).foregroundStyle(.secondary)
                    Text(KiyiL("Apple Takvim'deki etkinlikleri görüntülemek ve düzenlemek için takvim erişimi ver."))
                        .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                    Button(KiyiL("Takvim erişimi ver")) {model.requestAccess()}.buttonStyle(.borderedProminent)
                    Button(KiyiL("Takvim izinlerini aç")) {NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)}.buttonStyle(.link)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }
        .padding(.top,8).padding(.horizontal,6).padding(.bottom,8)
        .foregroundStyle(.white).buttonStyle(.borderless)
        .task {model.reload()}
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in model.reload() }
        .alert(KiyiL("Takvim işlemi tamamlanamadı"),isPresented:Binding(get:{model.errorKey != nil},set:{if !$0 {model.errorKey=nil}})) {Button(KiyiL("Tamam")){model.errorKey=nil}} message:{Text(KiyiL(model.errorKey ?? ""))}
    }
    private var month:some View {
        VStack(spacing:12) {
            HStack {
                Button {shift(-1)} label:{Image(systemName:"chevron.left")}.accessibilityLabel(KiyiL("Önceki ay"))
                Text(model.selectedDate.formatted(.dateTime.month(.wide).year().locale(locale))).fontWeight(.semibold).frame(maxWidth:.infinity)
                Button {shift(1)} label:{Image(systemName:"chevron.right")}.accessibilityLabel(KiyiL("Sonraki ay"))
            }
            HStack {Spacer();Button(KiyiL("Bugün")){model.selectedDate=Date()};Spacer()}
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:7) {
                ForEach(0..<7,id:\.self) {index in
                    Text(weekday(index)).font(.caption2).foregroundStyle(.secondary).frame(maxWidth:.infinity)
                }
                ForEach(Array(days.enumerated()),id:\.offset) {_,day in
                    if let day {
                        Button {model.selectedDate=day} label:{
                            Text(day.formatted(.dateTime.day().locale(locale))).font(.system(size:13,weight:.medium)).frame(maxWidth:.infinity).frame(height:28)
                                .background(Calendar.current.isDate(day,inSameDayAs:model.selectedDate) ? Color.effectiveAccent : Calendar.current.isDateInToday(day) ? Color.white.opacity(0.12) : .clear,in:RoundedRectangle(cornerRadius:8))
                        }.accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)))
                    } else {Color.clear.frame(height:28)}
                }
            }
            Text(KiyiL("Apple Takvim ile eşzamanlı")).font(.caption).foregroundStyle(.secondary)
        }
    }
    private var agenda:some View {
        VStack(alignment:.leading,spacing:12) {
            Text(model.selectedDate.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))).font(.system(size:15,weight:.semibold))
            if model.events.isEmpty {
                VStack(spacing:10) {Image(systemName:"calendar.badge.checkmark").font(.title2);Text(KiyiL("Bu gün için etkinlik yok."))}.foregroundStyle(.secondary).frame(maxWidth:.infinity,minHeight:100)
            } else {
                ScrollView {
                    LazyVStack(spacing:8) {
                        ForEach(model.events) {event in
                            Button {KiyiCalendarEditor.shared.show(model:model,event:event)} label:{
                                HStack(alignment:.top,spacing:10) {
                                    RoundedRectangle(cornerRadius:2).fill(Color(nsColor:model.calendars.first{$0.id==event.calendarID}?.color ?? .systemBlue)).frame(width:3)
                                    VStack(alignment:.leading,spacing:5) {
                                        Text(event.title).font(.system(size:14,weight:.semibold)).lineLimit(2)
                                        Text(event.allDay ? KiyiL("Tüm gün") : event.start.formatted(.dateTime.hour().minute().locale(locale))+" – "+event.end.formatted(.dateTime.hour().minute().locale(locale))).font(.caption).foregroundStyle(.secondary)
                                        if !event.location.isEmpty {Label(event.location,systemImage:"mappin").font(.caption).foregroundStyle(.secondary).lineLimit(1)}
                                        Text(model.calendars.first{$0.id==event.calendarID}?.title ?? "").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer(minLength:0)
                                    Image(systemName:"chevron.right").font(.caption2).foregroundStyle(.secondary)
                                }.padding(11).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12)).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
    private var days:[Date?] {
        let cal=Calendar.current
        let first=cal.date(from:cal.dateComponents([.year,.month],from:model.selectedDate))!
        let offset=(cal.component(.weekday,from:first)-cal.firstWeekday+7)%7
        let count=cal.range(of:.day,in:.month,for:first)!.count
        return Array(repeating:nil,count:offset)+(0..<count).map{cal.date(byAdding:.day,value:$0,to:first)}
    }
    private func weekday(_ i:Int)->String {
        let formatter=DateFormatter();formatter.locale=locale
        return formatter.veryShortStandaloneWeekdaySymbols[(Calendar.current.firstWeekday-1+i)%7]
    }
    private func shift(_ n:Int) {model.selectedDate=Calendar.current.date(byAdding:.month,value:n,to:model.selectedDate) ?? model.selectedDate}
}

@MainActor final class KiyiCalendarEditor:NSObject,NSWindowDelegate {
    static let shared=KiyiCalendarEditor()
    private var window:NSWindow?
    func show(model:KiyiCalendarStore,event:KiyiCalendarEntry?) {
        if let window {window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true);return}
        let panel=NSWindow(contentRect:NSRect(x:0,y:0,width:570,height:580),styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
        panel.title=KiyiL(event == nil ? "Etkinlik ekle" : "Etkinlik ayrıntıları")
        panel.minSize=NSSize(width:460,height:460);panel.isReleasedWhenClosed=false;panel.delegate=self
        let draft=KiyiCalendarDraft(date:Calendar.current.date(bySettingHour:Calendar.current.component(.hour,from:Date()),minute:0,second:0,of:model.selectedDate) ?? model.selectedDate,event:event,calendarID:model.defaultCalendarID)
        kiyiInstallLockContent(KiyiCalendarEditorView(model:model,draft:draft,close:{[weak panel] in panel?.close()}).environment(\.locale,Locale(identifier:Defaults[.kiyiLanguage])),in:panel)
        panel.setContentSize(NSSize(width:570,height:580))
        window=panel;panel.center();panel.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    func windowWillClose(_ notification:Notification) {window=nil}
}
private struct KiyiCalendarEditorView:View {
    @ObservedObject var model:KiyiCalendarStore
    @State var draft:KiyiCalendarDraft
    var close:()->Void
    @Default(.kiyiLanguage) private var language
    @State private var error:String?
    @State private var confirmingDelete=false
    private var writable:Bool {draft.original.map{entry in model.calendars.contains{$0.id==entry.calendarID && $0.writable}} ?? true}
    var body:some View {
        VStack(spacing:0) {
            ScrollView {
                Form {
                    TextField(KiyiL("Başlık"),text:$draft.title)
                    Picker(KiyiL("Takvim"),selection:$draft.calendarID) {
                        ForEach(model.calendars.filter{$0.writable || $0.id==draft.calendarID}) {Text($0.title).tag($0.id)}
                    }
                    Toggle(KiyiL("Tüm gün"),isOn:$draft.allDay).onChange(of:draft.allDay) {_,allDay in
                        if allDay {draft.start=Calendar.current.startOfDay(for:draft.start);draft.end=Calendar.current.date(byAdding:.day,value:1,to:draft.start)!}
                    }
                    DatePicker(KiyiL("Başlangıç"),selection:$draft.start,displayedComponents:draft.allDay ? [.date] : [.date,.hourAndMinute])
                    DatePicker(KiyiL("Bitiş"),selection:$draft.end,displayedComponents:draft.allDay ? [.date] : [.date,.hourAndMinute])
                    TextField(KiyiL("Konum"),text:$draft.location)
                    VStack(alignment:.leading) {Text(KiyiL("Notlar"));TextEditor(text:$draft.notes).frame(minHeight:110)}
                    if draft.allDay {Text(KiyiL("Tüm gün etkinliğinde bitiş tarihi, etkinliğin artık olmadığı ilk gündür.")).font(.caption).foregroundStyle(.secondary)}
                    if draft.original?.recurring == true {Text(KiyiL("Değişiklik ve silme yalnız bu tekrar için uygulanır.")).font(.caption).foregroundStyle(.secondary)}
                }.formStyle(.grouped).disabled(!writable)
            }
            if !writable {Text(KiyiL("Bu takvim salt okunur. Yazılabilir bir takvim seç.")).font(.caption).padding(.horizontal)}
            if let error {Text(KiyiL(error)).font(.caption).foregroundStyle(.red).padding(.horizontal)}
            Divider()
            HStack {
                if draft.original != nil {Button(KiyiL("Etkinliği sil"),role:.destructive){confirmingDelete=true}.disabled(!writable)}
                Spacer()
                Button(KiyiL("Vazgeç"),action:close).keyboardShortcut(.cancelAction)
                Button(KiyiL("Kaydet")) {perform {try model.save(draft)}}.keyboardShortcut(.defaultAction).disabled(!writable)
            }.padding(18)
        }
        .environment(\.locale,Locale(identifier:language))
        .alert(KiyiL("Etkinlik silinsin mi?"),isPresented:$confirmingDelete) {
            Button(KiyiL("Vazgeç"),role:.cancel){}
            Button(KiyiL("Etkinliği sil"),role:.destructive){if let entry=draft.original {perform {try model.delete(entry)}}}
        } message:{Text(KiyiL("Bu etkinlik Apple Takvim'den de kaldırılır. Tekrarlıyorsa yalnız bu tekrar silinir."))}
    }
    private func perform(_ operation:()throws->Void) {
        do {try operation();close()}
        catch let failure as KiyiCalendarError {error=failure.key}
        catch {self.error="Takvim değişikliği kaydedilemedi. İzinleri ve takvim hesabını kontrol et."}
    } 
}

/// Keyboard/VoiceOver alternative to the same notch calendar, without forcing
/// the non-activating island panel to take keyboard focus.
@MainActor final class KiyiCalendarWindow:NSObject,NSWindowDelegate {
    static let shared=KiyiCalendarWindow()
    private var window:NSWindow?
    func show() {
        if let window {window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true);return}
        let panel=NSWindow(contentRect:NSRect(x:0,y:0,width:740,height:460),styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
        panel.title=KiyiL("Takvim");panel.minSize=NSSize(width:440,height:360)
        panel.isReleasedWhenClosed=false;panel.delegate=self
        kiyiInstallLockContent(KiyiCalendarPanel().padding(18).background(Color.black).preferredColorScheme(.dark),in:panel)
        panel.setContentSize(NSSize(width:740,height:460))
        window=panel;panel.center();panel.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    func windowWillClose(_ notification:Notification) {window=nil}
}
