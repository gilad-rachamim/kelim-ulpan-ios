import XCTest

final class UlpanUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func launch(seenGuide: Bool = true, seedWav: Bool = false) {
        // הווים נקראים באפליקציה רק בתוך #if DEBUG
        app.launchEnvironment = ["UITEST_RESET": "1", "UITEST_OFFLINE": "1", "UITEST_FAKEMIC": "1"]
        if seedWav { app.launchEnvironment["UITEST_SEED_WAV"] = "1" }
        // ארגומנט הפעלה גובר על מה שהאפליקציה שומרת, ולכן בבדיקת המדריך לא מעבירים אותו בכלל
        app.launchArguments = seenGuide ? ["-seenGuide", "YES"] : []
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func match(_ q: XCUIElementQuery, _ part: String) -> XCUIElement {
        q.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }
    private func webButton(_ part: String) -> XCUIElement { match(app.webViews.buttons, part) }
    private func webLink(_ part: String) -> XCUIElement { match(app.webViews.links, part) }
    private func text(_ part: String) -> XCUIElement { match(app.staticTexts, part) }

    private func appears(_ e: XCUIElement, _ wait: TimeInterval = 20, _ file: StaticString = #filePath, _ line: UInt = #line) {
        if !e.waitForExistence(timeout: wait) {
            shot("missing")
            print(app.debugDescription)
            XCTFail("missing \(e)", file: file, line: line)
        }
    }

    private func gone(_ e: XCUIElement, _ wait: TimeInterval = 10, _ file: StaticString = #filePath, _ line: UInt = #line) {
        let x = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: e)
        XCTAssertEqual(XCTWaiter().wait(for: [x], timeout: wait), .completed, "still there \(e)", file: file, line: line)
    }

    /// לוחץ, ואם צריך גולל קודם אל האלמנט
    private func tap(_ e: XCUIElement, _ file: StaticString = #filePath, _ line: UInt = #line) {
        appears(e, 20, file, line)
        // כפתור בדף שנמצא מתחת ללשוניות התחתונות נחשב "ניתן להקשה", אבל ההקשה נופלת על הלשונית: גוללים אותו מעליהן
        for _ in 0..<8 where !e.isHittable || (app.webViews.firstMatch.exists && e.frame.maxY > app.frame.maxY - 85) {
            if e.frame.midY < app.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
        }
        e.tap()
    }

    private func hideKeyboard() {
        for name in ["Done", "סיום"] where app.buttons[name].exists {
            app.buttons[name].firstMatch.tap()
            break
        }
        gone(app.keyboards.firstMatch)
    }

    private func type(_ text: String, into field: XCUIElement) {
        tap(field)
        appears(app.keyboards.firstMatch, 10)
        field.typeText(text)
        hideKeyboard()
    }

    /// גיליון השיתוף של iOS נפתח, ונסגר
    private func closeShareSheet() {
        let sheet = app.otherElements["ActivityListView"]
        appears(sheet, 30)
        shot("share-sheet")
        let close = app.buttons.matching(NSPredicate(format: "identifier == 'header.closeButton' OR label == 'Close' OR label == 'סגירה'")).firstMatch
        if close.waitForExistence(timeout: 3) {
            close.tap()
        } else {
            // ב-iOS 26 הגיליון נפתח כחלון קופץ בלי כפתור סגירה: נוגעים מחוצה לו
            let f = sheet.frame
            let y = f.minY > 200 ? f.minY - 60 : f.maxY + 60
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: y)).tap()
        }
        gone(sheet)
    }

    private func assertHome() { appears(webButton("שיר חדש"), 30) }

    func testFirstRunGuide() {
        launch(seenGuide: false)
        appears(app.staticTexts["מהמילים עד השיר"])
        shot("guide")
        tap(app.buttons["לאולפן"])
        gone(app.staticTexts["מהמילים עד השיר"])
        assertHome()
        tap(app.buttons["איך זה עובד"])
        tap(app.buttons["דלג"])
        gone(app.staticTexts["מהמילים עד השיר"])
    }

    /// הכפתורים המקוריים לא מסתירים את הקישור "בית" ואת סרגל הלשוניות של הדף
    func testNativeBarDoesNotCoverPage() {
        launch()
        assertHome()
        let native = [app.buttons["איך זה עובד"], app.buttons["ההקלטות שלי"]]
        native.forEach { appears($0) }
        shot("home")
        tap(webLink("אולפן וקריוקי"))
        let home = app.webViews.links["לדף הבית"].firstMatch
        appears(home)
        appears(app.buttons["חזרה"])
        let tab = webLink("🏠")
        appears(tab)
        shot("ulpan-bars")
        for b in native + [app.buttons["חזרה"]] {
            XCTAssertFalse(b.frame.intersects(home.frame), "\(b.label) covers the home link")
            XCTAssertFalse(b.frame.intersects(tab.frame), "\(b.label) covers the tab bar")
        }
        XCTAssertTrue(home.isHittable)
        XCTAssertTrue(tab.isHittable)
        app.buttons["חזרה"].tap()
        assertHome()
        tap(webLink("✍️"))
        tap(app.webViews.links["לדף הבית"].firstMatch)
        assertHome()
    }

    func testNewSongAndDelete() {
        launch()
        assertHome()
        XCTAssertFalse(app.webViews.buttons["למחוק"].exists, "the demo song must not be deletable")
        tap(webButton("שיר חדש"))
        appears(app.webViews.textFields.firstMatch)
        tap(app.webViews.links["לדף הבית"].firstMatch)
        assertHome()
        let delete = app.webViews.buttons["למחוק"].firstMatch
        tap(delete)
        tap(app.alerts.buttons["ביטול"])
        appears(delete)
        tap(delete)
        tap(app.alerts.buttons["אישור"])
        gone(delete)
        shot("deleted")
    }

    func testShelfEmpty() {
        launch()
        tap(app.buttons["ההקלטות שלי"])
        appears(text("עוד אין שירים שמורים"))
        shot("shelf-empty")
    }

    func testShelfPlayShareDelete() {
        launch(seedWav: true)
        assertHome()
        tap(app.buttons["ההקלטות שלי"])
        let row = app.staticTexts["שיר ניסיון"]
        appears(row)
        shot("shelf")
        let cell = app.cells.containing(.staticText, identifier: "שיר ניסיון").firstMatch
        cell.buttons.firstMatch.tap()
        XCTAssertEqual(app.state, .runningForeground)
        cell.buttons.element(boundBy: cell.buttons.count - 1).tap()
        closeShareSheet()
        row.swipeRight()
        // כיוון ההחלקה תלוי בכיוון הכתיבה: אם לא נחשף כפתור, מחליקים לצד השני
        let delete = app.buttons.matching(NSPredicate(format: "label == 'Delete' OR label == 'מחיקה' OR label == 'מחק'")).firstMatch
        if !delete.waitForExistence(timeout: 3) { row.swipeLeft() }
        tap(delete)
        gone(row)
        appears(text("עוד אין שירים שמורים"))
    }

    /// המסלול המלא: מילים, לחן, הקלטה, MP3, שמירה ושיתוף, ומחיקה מהמדף
    func testWriteComposeRecordAndSave() {
        launch()
        assertHome()
        tap(webButton("שיר חדש"))
        type("בוקר של שמחה", into: app.webViews.textFields["הנושא"].firstMatch)
        let next = webButton("הבא")
        for step in 2...4 {
            tap(next)
            appears(text("שלב \(step) מתוך 5"))
        }
        let empty = app.webViews.textFields.matching(NSPredicate(format: "placeholderValue == %@", "השורה הראשונה"))
        type("אור חדש עולה בבוקר", into: empty.firstMatch)
        type("והלב שלי שר שוב", into: empty.firstMatch)
        tap(next)
        appears(text("שלב 5 מתוך 5"))
        type("שיר בדיקה", into: app.webViews.textFields["שם השיר"].firstMatch)
        shot("milim-song")
        tap(webLink("לשלב הבא"))

        tap(webButton("לנגן את כל השיר"))
        appears(webButton("לעצור"))
        shot("lachan-playing")
        tap(webButton("לעצור"))
        appears(webButton("לנגן את כל השיר"))

        tap(webLink("🎙"))
        appears(text("השיר: שיר בדיקה"), 90)
        tap(app.webViews.buttons["⏺ להקליט"].firstMatch)
        let stop = webButton("לסיים")
        appears(stop, 30)
        shot("recording")
        sleep(5)
        if stop.exists { stop.tap() } // ההקלטה נעצרת גם לבד בסוף השיר
        let listen = webButton("לשמוע את השיר")
        appears(listen, 90)
        appears(text("הקלטה 1"))
        appears(text("✓"), 90)
        shot("take")
        tap(listen)
        let playing = app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "❚❚", "לעצור")).firstMatch
        appears(playing, 30)
        tap(playing)
        appears(listen)

        tap(webButton("להכין את השיר"))
        let download = app.webViews.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "להוריד MP3")).firstMatch
        appears(download, 120)
        shot("mp3")
        tap(download)
        closeShareSheet()
        tap(app.webViews.buttons["לשתף"].firstMatch)
        closeShareSheet()

        tap(app.buttons["ההקלטות שלי"])
        appears(app.staticTexts["שיר בדיקה"])
        shot("shelf-mp3")
    }
}
