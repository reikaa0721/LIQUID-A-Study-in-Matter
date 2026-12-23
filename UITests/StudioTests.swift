import XCTest

final class StudioTests: XCTestCase {
    @MainActor func testStudio() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-keepControls"]
        app.launch()
        func capture(_ name: String) {
            let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            image.name = name
            image.lifetime = .keepAlways
            add(image)
        }
        func tap(_ id: String) {
            let target = app.descendants(matching: .any)[id]
            XCTAssertTrue(target.waitForExistence(timeout: 20), id)
            target.tap()
        }
        let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.2, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.35)))
        capture("Crystal")
        for i in 1...3 {
            tap("studio.material")
            tap("panel.material.\(i)")
            sleep(1)
            capture("Study \(i)")
        }
        tap("studio.lab")
        capture("Laboratory")
        tap("panel.done")
        tap("studio.reverie")
        sleep(3)
        capture("Reverie")
        center.doubleTap()
        XCTAssertTrue(app.buttons["studio.lab"].waitForExistence(timeout: 15))
    }
}
