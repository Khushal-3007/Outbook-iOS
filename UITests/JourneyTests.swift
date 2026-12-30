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
    func test000Start(){
        start("CleanInstall",[])
        path(["Start learning","Start lesson"])
        check("Flip board")
        capture("first")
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
        let input=app.textFields.firstMatch
        if input.waitForExistence(timeout:5){
            input.tap();input.typeText("zznosuchopening")
            check("Clear filters")
            tap("Clear filters")
            tap("Close search")
        }
        capture("catalog")
    }
    func test03Storage(){
        start("Data")
        path(["You","Data & backup"])
        for name in ["Study backup","Offline library","Manage local data"] {
            if tap(name){capture(name);back()}
        }
        start("Profile")
        path(["You","My repertoire"])
        check("Saved lines")
        back()
        tap("My roadmap")
        capture("plan")
    }
    func test01Today(){
        start("Today")
        path(["Learn","Lab","Play","You","Today","Reviews"])
        check("Review")
        back()
        tap("Daily plan")
        capture("plan")
        tap("30 minutes")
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
            if app.keyboards.firstMatch.exists {app.swipeDown()}
            let pane=app.scrollViews.firstMatch
            if pane.exists {pane.swipeUp()}
            check("Preview line")
            capture("reply")
            if tap("Preview line"){check("Explore line");capture("line");tap("Close")}
            tap("Report")
            tap("Cancel")
            tap("Read latest answer")
            tap("Pause speech")
            tap("Resume speech")
            tap("Stop speech")
        } else {print("AUDIT|OpenUI|missing|Question field")}
    }
    func test09Extra(){
        start("Setup",[])
        path(["Personalize my plan","Continue","Try four positions","Skip","Explore Learn"])
        start("Concept")
        path(["Learn","Chess basics","Read a move","Try on the board"])
        start("Course")
        path(["Learn","Italian Game","Practice","Done"])
        start("Book")
        path(["Learn","Saved lines"])
        start("Game")
        path(["Lab","Import game"])
        let text=app.textViews.firstMatch
        if text.exists {
            text.tap(); text.typeText("1. f3 e5 2. g4 Qh4# 0-1")
            app.swipeUp()
            path(["Check game","White","I confirm this game has ended","Import and review"])
            capture("pgn")
        }
        start("Mate")
        path(["Play","Tactics & drills","Mate in one"])
        for i in 1...4 {tap("Hint \(i) of 6")}
        path(["Reveal answer","Show move"])
        capture("hint")
        start("Daily")
        path(["Today","Daily plan","Practice an opening"])
        check("Start practice")
        start("Insights")
        path(["You","Last seven days"])
        check("Practice record")
        start("Backup")
        path(["You","Data & backup","Study backup","Prepare backup"])
        capture("prepared")
    }
}
