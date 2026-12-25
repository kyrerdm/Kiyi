import AppKit
import EventKit
import Combine

struct KiyiCalendarSource:Identifiable,Equatable {
    var id:String;var title:String;var color:NSColor;var writable:Bool
}
struct KiyiCalendarEntry:Identifiable {
    var id:String;var eventIdentifier:String;var calendarID:String
    var title:String;var location:String;var notes:String
    var start:Date;var end:Date;var allDay:Bool;var recurring:Bool
}
struct KiyiCalendarDraft {
    var original:KiyiCalendarEntry?
    var title="";var location="";var notes="";var calendarID=""
    var start:Date;var end:Date;var allDay=false
    init(date:Date,event:KiyiCalendarEntry?,calendarID:String) {
        original=event;self.calendarID=event?.calendarID ?? calendarID
        title=event?.title ?? "";location=event?.location ?? "";notes=event?.notes ?? ""
        start=event?.start ?? date;end=event?.end ?? date.addingTimeInterval(3600);allDay=event?.allDay ?? false
    }
    func validate(calendars:[KiyiCalendarSource]) throws {
        guard !title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else {throw KiyiCalendarError.invalidTitle}
        guard end>start else {throw KiyiCalendarError.invalidDates}
        guard calendars.contains(where:{$0.id==calendarID && $0.writable}) else {throw KiyiCalendarError.readOnly}
        if let original,!calendars.contains(where:{$0.id==original.calendarID && $0.writable}) {throw KiyiCalendarError.readOnly}
    }
}
enum KiyiCalendarError:Error {
    case invalidTitle,invalidDates,readOnly,missing,permission
    var key:String {
        switch self {
        case .invalidTitle:return "Etkinliğe bir başlık yaz."
        case .invalidDates:return "Bitiş, başlangıçtan sonra olmalı."
        case .readOnly:return "Bu takvim salt okunur. Yazılabilir bir takvim seç."
        case .missing:return "Etkinlik değişmiş veya silinmiş. Takvimi yenile."
        case .permission:return "Takvim erişimi gerekli."
        }
    }
}
@MainActor final class KiyiCalendarStore:ObservableObject {
    static let shared=KiyiCalendarStore()
    @Published var selectedDate=Date() {didSet {reload()}}
    @Published var filter="all" {didSet {reload()}}
    @Published private(set) var calendars:[KiyiCalendarSource]=[]
    @Published private(set) var events:[KiyiCalendarEntry]=[]
    @Published private(set) var authorization=EKEventStore.authorizationStatus(for:.event)
    @Published var errorKey:String?
    #if KIYI_LAYOUT_CHECKS
    private var isFixture=false
    static func layoutFixture()->KiyiCalendarStore {
        let value=KiyiCalendarStore();value.isFixture=true;value.authorization = .fullAccess
        value.calendars=[.init(id:"test",title:"Kıyı · Example calendar",color:.systemTeal,writable:true),.init(id:"readonly",title:"Read-only",color:.systemOrange,writable:false)]
        let start=Calendar.current.startOfDay(for:Date())
        var entries:[KiyiCalendarEntry]=[]
        for index in 0..<9 {
            let id="fixture-\(index)"
            let calendarID=index%2==0 ? "test" : "readonly"
            let title=index%2==0 ? "Kıyı · Planlama ve tasarım değerlendirmesi / Kalenderbesprechung" : "Example event"
            let date=start.addingTimeInterval(Double(index+9)*3600)
            let entry=KiyiCalendarEntry(id:id,eventIdentifier:id,calendarID:calendarID,title:title,location:"Example location",notes:"",start:date,end:date.addingTimeInterval(3600),allDay:index==0,recurring:false)
            entries.append(entry)
        }
        value.events=entries
        return value
    }
    #endif
    private let store=EKEventStore()
    private var observer:AnyCancellable?
    var authorized:Bool {authorization == .fullAccess}
    var defaultCalendarID:String {store.defaultCalendarForNewEvents?.calendarIdentifier ?? calendars.first(where:{$0.writable})?.id ?? ""}
    private init() {
        observer=NotificationCenter.default.publisher(for:.EKEventStoreChanged).receive(on:DispatchQueue.main).sink { [weak self] _ in self?.reload() }
    }
    func requestAccess() {
        Task {
            do {_ = try await store.requestFullAccessToEvents();reload()}
            catch {errorKey=KiyiCalendarError.permission.key;reload()}
        }
    }
    func reload() {
        #if KIYI_LAYOUT_CHECKS
        if isFixture {return}
        #endif
        authorization=EKEventStore.authorizationStatus(for:.event)
        guard authorized else {calendars=[];events=[];return}
        let sources=store.calendars(for:.event)
        calendars=sources.map{KiyiCalendarSource(id:$0.calendarIdentifier,title:$0.title,color:NSColor(cgColor:$0.cgColor) ?? .systemBlue,writable:$0.allowsContentModifications)}.sorted{$0.title.localizedStandardCompare($1.title) == .orderedAscending}
        if filter != "all" && !sources.contains(where:{$0.calendarIdentifier==filter}) {filter="all";return}
        let start=Calendar.current.startOfDay(for:selectedDate)
        guard let end=Calendar.current.date(byAdding:.day,value:1,to:start) else {return}
        let chosen=filter=="all" ? sources : sources.filter{$0.calendarIdentifier==filter}
        guard !chosen.isEmpty else {events=[];return}
        events=store.events(matching:store.predicateForEvents(withStart:start,end:end,calendars:chosen)).map(Self.entry).sorted{$0.allDay != $1.allDay ? $0.allDay : $0.start<$1.start}
    }
    private static func entry(_ event:EKEvent)->KiyiCalendarEntry {
        let identifier=event.eventIdentifier ?? event.calendarItemIdentifier
        return .init(id:identifier+"-"+String(event.startDate.timeIntervalSince1970),eventIdentifier:identifier,calendarID:event.calendar.calendarIdentifier,title:event.title ?? "",location:event.location ?? "",notes:event.notes ?? "",start:event.startDate,end:event.endDate,allDay:event.isAllDay,recurring:event.hasRecurrenceRules)
    }
    private func original(_ entry:KiyiCalendarEntry) throws -> EKEvent {
        // Resolve this occurrence again; event(withIdentifier:) alone can resolve
        // a different occurrence of a repeating series.
        let start=Calendar.current.startOfDay(for:entry.start)
        let end=Calendar.current.date(byAdding:.day,value:1,to:start)!
        guard let calendar=store.calendar(withIdentifier:entry.calendarID),calendar.allowsContentModifications else {throw KiyiCalendarError.readOnly}
        let found=store.events(matching:store.predicateForEvents(withStart:start,end:end,calendars:[calendar])).first {
            ($0.eventIdentifier ?? $0.calendarItemIdentifier)==entry.eventIdentifier && abs($0.startDate.timeIntervalSince(entry.start))<1
        }
        guard let found else {throw KiyiCalendarError.missing}
        guard (found.title ?? "")==entry.title,(found.location ?? "")==entry.location,
              (found.notes ?? "")==entry.notes,found.endDate==entry.end,found.isAllDay==entry.allDay else {throw KiyiCalendarError.missing}
        return found
    }
    func save(_ draft:KiyiCalendarDraft) throws {
        #if KIYI_LAYOUT_CHECKS
        if isFixture {throw KiyiCalendarError.permission}
        #endif
        guard EKEventStore.authorizationStatus(for:.event) == .fullAccess else {throw KiyiCalendarError.permission}
        reload();try draft.validate(calendars:calendars)
        guard let calendar=store.calendar(withIdentifier:draft.calendarID),calendar.allowsContentModifications else {throw KiyiCalendarError.readOnly}
        let event=try draft.original.map(original) ?? EKEvent(eventStore:store)
        event.title=draft.title.trimmingCharacters(in:.whitespacesAndNewlines);event.location=draft.location;event.notes=draft.notes
        event.calendar=calendar;event.startDate=draft.start;event.endDate=draft.end;event.isAllDay=draft.allDay
        try store.save(event,span:.thisEvent,commit:true)
        selectedDate=draft.start
    }
    func delete(_ entry:KiyiCalendarEntry) throws {
        #if KIYI_LAYOUT_CHECKS
        if isFixture {throw KiyiCalendarError.permission}
        #endif
        guard EKEventStore.authorizationStatus(for:.event) == .fullAccess else {throw KiyiCalendarError.permission}
        let event=try original(entry)
        try store.remove(event,span:.thisEvent,commit:true);reload()
    }
}
