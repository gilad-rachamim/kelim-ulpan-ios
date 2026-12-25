import XCTest
@testable import Ulpan

final class UlpanTests: XCTestCase {
    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    // להוסיף כאן בדיקה לכל לוגיקה של האפליקציה (חישוב, פיצול קבצים, עיצוב טקסט, קלט פגום)
}
