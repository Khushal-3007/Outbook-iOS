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
    func test01Welcome(){
        start("Welcome",["-welcomeDone","NO"])
        path(["Personalize my plan","Continue","Skip starting check","Go to Today"])
        check("Learn")
        start("Skip",["-welcomeDone","NO"])
        path(["Personalize my plan","Skip setup and explore Learn"])
        check("Openings")
        start("FirstLesson",["-welcomeDone","NO"])
        path(["Start learning","Start lesson"])
        check("Flip board")
    }
    func test02Desk(){
        start("Desk",["-verify","-deskPreview"])
        check("Flip board")
        for name in ["Flip board","Flip board","Previous move","Next move","Moves","Branches","Analysis","Coach","Bookmark"] {tap(name)}
        if app.alerts.firstMatch.exists {tap("Save");tap("Undo")}
        for option in ["Go to end","Go to start","Copy FEN","Add to White repertoire","Add to Black repertoire","Remove from repertoire"]{
            if tap("Study options") && !tap(option) {app.coordinate(withNormalizedOffset:CGVector(dx:0.1,dy:0.75)).tap()}
        }
        capture("tools")
        tap("Done")
        check("Learn")
    }
    func test03Lab(){
        start("FreeStudy")
        path(["Lab","New board"])
        check("Flip board")
        path(["e2","e4"])
        capture("move")
        tap("Done")
        start("Position")
        path(["Lab","Set position"])
        check("Position editor")
        for name in ["Flip","Eraser","Board options","Reset to start","Reset","Open new study"]{tap(name)}
        capture("editor")
        start("Import")
        path(["Lab","Import game"])
        check("Import game")
        tap("I confirm this game has ended")
        tap("Check game")
        capture("empty")
        start("Library")
        path(["Lab","Saved positions"])
        check("Saved lines")
    }
    func test04Learn(){
        start("Learn")
        path(["Learn","Chess basics"])
        check("Read a move")
        tap("Read a move")
        capture("concept")
        back(); back()
        tap("Italian Game")
        check("Study line")
        tap("Study line")
        check("Flip board")
        start("Catalog")
        path(["Learn","Search 3,865 lines"])
        let input=app.textFields.firstMatch
        if input.waitForExistence(timeout:4){
            input.tap();input.typeText("zznosuchopening")
            print("AUDIT|Catalog|typed|No-match query")
            check("Clear filters")
            tap("Clear filters")
            tap("Close search")
        }
        capture("results")
    }
    func test05Practice(){
        for skill in ["Recall","Reason","Adapt","Transfer"]{
            start(skill)
            path(["Play",skill])
            check("Start practice")
            tap("Start practice")
            check("Flip")
            tap("Flip")
            tap("Hint 1 of 6")
            capture("round")
            tap("Setup")
        }
        start("Tactics")
        path(["Play","Tactics & drills","Mate in one"])
        capture("mate")
        start("History")
        path(["Play","Practice history"])
        check("Practice record")
        start("Schedule")
        path(["Play","Review queue"])
        capture("reviews")
    }
    func test06Profile(){
        start("Settings")
        path(["You","Profile & settings"])
        check("Board & pieces")
        for name in ["Local profile","Your roadmap","Study & analysis","Board & pieces","Voice & accessibility"] {
            if tap(name) {
                if name=="Board & pieces" {for toggle in ["Coordinates","Legal destinations","Piece letters","Move sounds","Haptics"]{if tap(toggle){tap(toggle)}}}
                capture(name);back()
            }
        }
        start("Storage")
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
    func test07Today(){
        start("Today")
        path(["Learn","Lab","Play","You","Today","Reviews"])
        check("Review")
        back()
        tap("Daily plan")
        capture("plan")
        tap("30 minutes")
    }

    func test08Reply(){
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
        start("Setup",["-welcomeDone","NO"])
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
