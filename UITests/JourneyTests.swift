import XCTest

final class JourneyTests:XCTestCase {
    let app = XCUIApplication()
    var route = ""
    override func setUp() { continueAfterFailure = true }
    func start(_ name:String,_ args:[String] = ["-welcomeDone","YES"]) {
        route=name
        app.launchArguments=args+["-AppleLanguages","(en)"]
        app.launch()
        print("AUDIT|"+route+"|launch|"+String(app.wait(for:.runningForeground,timeout:10)))
    }
    func element(_ text:String)->XCUIElement {
        let match = NSPredicate(format:"label ==[c] %@ OR label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@ OR identifier == %@",text,text+",",text+" ",text)
        let button=app.buttons.matching(match).firstMatch
        if button.exists {return button}
        return app.descendants(matching:.any).matching(match).firstMatch
    }
    func capture(_ tag:String){
        let image=XCTAttachment(screenshot:app.screenshot())
        image.name=route+"-"+tag
        image.lifetime = .keepAlways
        add(image)
    }
    @discardableResult func tap(_ text:String)->Bool{
        var item=element(text)
        if !item.exists { Thread.sleep(forTimeInterval:0.45); item=element(text) }
        guard item.exists else {print("AUDIT|\(route)|missing|\(text)");return false}
        guard item.isEnabled else {print("AUDIT|\(route)|disabled|\(text)");return false}
        if !item.isHittable {app.swipeUp()}
        guard item.isHittable else {print("AUDIT|\(route)|obscured|\(text)");return false}
        item.tap()
        print("AUDIT|\(route)|tap|\(text)")
        return true
    }
    func path(_ labels:[String]){
        for label in labels {if !tap(label){break}}
    }
    func check(_ text:String){
        let present=element(text).waitForExistence(timeout:3)
        print("AUDIT|\(route)|\(present ? "confirmed":"unconfirmed")|\(text)")
    }
    func back(){
        let b=app.navigationBars.buttons.firstMatch
        if b.exists && b.isHittable{b.tap();print("AUDIT|\(route)|tap|Navigation back")}
    }
    func test02Study(){
        start("ReplayCourse")
        path(["Learn","Italian Game"])
        check("Study line")
        tap("Study line")
        check("Flip board")
        capture("board")
        start("Find")
        path(["Learn","Search 3,865 lines"])
        capture("beforeQuery")
        let input=app.textFields.firstMatch
        if input.waitForExistence(timeout:5){
            input.tap();input.typeText("zznosuchopening")
            check("Clear filters")
            tap("Clear filters")
            tap("Close search")
        }
        capture("catalog")
    }
    func test00Reply(){
        start("OpenUI",["-verify","-deskPreview"])
        check("Flip board")
        let fields=app.textViews.firstMatch
        let field=fields.exists ? fields : app.textFields.firstMatch
        if field.waitForExistence(timeout:6) {
            field.tap()
            field.typeText("What about Nc6?")
            tap("Send question")
            Thread.sleep(forTimeInterval:1)
            let pane=app.scrollViews.firstMatch
            if pane.exists && !element("Preview line").isHittable {pane.swipeUp()}
            check("Preview line")
            capture("reply")
            if tap("Preview line"){check("Explore line");capture("line");tap("Close")}
        } else {print("AUDIT|OpenUI|missing|Question field")}
    }
}
