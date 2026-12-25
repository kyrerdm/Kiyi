import AppKit
@main struct CalendarChecks {
    static func main() throws {
        let start=Date(timeIntervalSince1970:1000)
        let writable=KiyiCalendarSource(id:"write",title:"Test",color:.blue,writable:true)
        let readOnly=KiyiCalendarSource(id:"read",title:"Read",color:.red,writable:false)
        var draft=KiyiCalendarDraft(date:start,event:nil,calendarID:"write")
        func rejects(_ value:KiyiCalendarDraft,_ expected:KiyiCalendarError) {
            do {try value.validate(calendars:[writable,readOnly]);fatalError("Expected validation rejection")}
            catch let error as KiyiCalendarError {precondition(error.key==expected.key)}
            catch {fatalError("Unexpected error")}
        }
        rejects(draft,.invalidTitle)
        draft.title=" Kıyı test ";try draft.validate(calendars:[writable,readOnly])
        draft.end=start;rejects(draft,.invalidDates)
        draft.end=start.addingTimeInterval(3600);draft.calendarID="read";rejects(draft,.readOnly)
        draft.calendarID="missing";rejects(draft,.readOnly)
        let original=KiyiCalendarEntry(id:"occurrence",eventIdentifier:"series",calendarID:"read",title:"Existing",location:"",notes:"",start:start,end:start.addingTimeInterval(3600),allDay:false,recurring:true)
        draft=KiyiCalendarDraft(date:start,event:original,calendarID:"write")
        draft.calendarID="write";rejects(draft,.readOnly)
        precondition(draft.original?.id=="occurrence" && draft.original?.recurring==true)
        print("PASS: calendar draft validation, dates, writable destinations, read-only originals and occurrence identity; no personal calendar data written")
    }
}
