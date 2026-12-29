import SwiftUI

private let wine = Color(red:0.24,green:0.065,blue:0.14)
private let ivory = Color(red:1,green:0.96,blue:0.91)

struct Cover<Action:View,Links:View>:View {
    let title:String
    let detail:String
    @ViewBuilder var action:()->Action
    @ViewBuilder var links:()->Links
    var body:some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
                    VStack(alignment:.leading,spacing:6) {
                        Text(title).font(.system(size:48,weight:.regular,design:.serif))
                            .tracking(-1).lineLimit(3).minimumScaleFactor(0.65)
                            .accessibilityAddTraits(.isHeader)
                        Text(detail).font(.body).fixedSize(horizontal:false,vertical:true)
                    }.frame(maxWidth:geo.size.width * 0.53,alignment:.leading)
                        .shadow(color:ivory.opacity(0.94),radius:3)
                    Spacer(minLength:72)
                    action().buttonStyle(CoverButton()).frame(maxWidth:.infinity).padding(.bottom,8)
                    VStack(spacing:0) {
                        Group(subviews:links()) { items in
                            ForEach(items) { item in
                                if item.id != items.first?.id { Divider().overlay(wine.opacity(0.25)) }
                                item
                            }
                        }
                    }.padding(.horizontal,18).padding(.vertical,4)
                        .background(ivory.opacity(0.91),in:RoundedRectangle(cornerRadius:20))
                }.buttonStyle(.plain).foregroundStyle(wine).tint(wine)
                    .padding(.horizontal,24).padding(.top,8).padding(.bottom,12)
                    .frame(minHeight:geo.size.height)
            }.scrollIndicators(.hidden)
        }
    }
}
struct CoverButton:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        HStack(spacing:16) {
            configuration.label
            Image(systemName:"arrow.right")
        }.font(.system(.title3,design:.serif)).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal,32).frame(minHeight:52).background(wine,in:Capsule())
            .foregroundStyle(ivory).opacity(configuration.isPressed ? 0.76 : 1)
    }
}
struct PaperButton:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(.headline,design:.serif))
            .lineLimit(1).minimumScaleFactor(0.72).padding(.horizontal,18)
            .frame(minHeight:46).foregroundStyle(ivory)
            .background(wine,in:Capsule()).opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
    }
}

// Section structure keeps the content and accessibility order of each chapter.
struct Chapter<Content:View>:View {
    @ViewBuilder var content:()->Content
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:24) {
                ForEach(sections:content()) { part in
                    VStack(alignment:.leading,spacing:0) {
                        if !part.header.isEmpty {
                            part.header.font(.system(.title2,design:.serif))
                                .accessibilityAddTraits(.isHeader).padding(.bottom,10)
                        }
                        Rectangle().fill(Color.ink.opacity(0.38)).frame(height:0.75)
                        ForEach(part.content) { row in
                            row.frame(maxWidth:.infinity,minHeight:46,alignment:.leading)
                                .padding(.vertical,6)
                            Divider().overlay(Color.ink.opacity(0.13))
                        }
                        if !part.footer.isEmpty {
                            part.footer.font(.subheadline).foregroundStyle(.secondary).padding(.top,10)
                        }
                    }
                }
            }.font(.system(.body,design:.serif)).lineSpacing(2)
                .multilineTextAlignment(.leading).padding(.horizontal,24).padding(.vertical,16)
        }.scrollIndicators(.hidden).navigationBarTitleDisplayMode(.inline)
            .foregroundStyle(Color.ink).tint(Color.sage).buttonBorderShape(.capsule)
            .toggleStyle(PressSwitch()).textFieldStyle(.roundedBorder)
    }
}
