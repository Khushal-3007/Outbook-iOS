import SwiftUI
@main struct Outbook: App {
 var body: some Scene { WindowGroup { Text("Outbook").task { await verify() } } }
}
func verify() async {
 guard CommandLine.arguments.contains("-verify") else{return}
 let report = String(cString: ob_engine(Bundle.main.path(forResource:"engine",ofType:"nnue")!, "startpos moves e2e4 e7e5 g1f3",700,12))
 try? report.write(to: URL.documentsDirectory.appending(path:"report.log"), atomically:true,encoding:.utf8)
}
