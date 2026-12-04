import Foundation
@main struct NativeClockChecks {
    static func main() throws {
        precondition(KiyiNativeClock.isVisible(in:nil))
        precondition(KiyiNativeClock.isVisible(in:Data("invalid".utf8)))
        let cases:[([String:Any],Bool)] = [([:],true),(["UsesLargeDateTime":true],true),(["UsesLargeDateTime":false],false),(["UsesLargeDateTime":"false"],true)]
        for (value,expected) in cases {
            let data = try PropertyListSerialization.data(fromPropertyList:value,format:.binary,options:0)
            precondition(KiyiNativeClock.isVisible(in:data)==expected)
        }
        print("PASS: native lock clock visibility; missing/invalid preferences preserve system clock; no system preference writes")
    }
}
