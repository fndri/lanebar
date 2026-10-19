import Foundation

struct AppData: Codable {
    var version: Int = 1
    var tabs: [TodoTab]

    static var defaultData: AppData {
        AppData(tabs: [TodoTab(name: "Main")])
    }
}
