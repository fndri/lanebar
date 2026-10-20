import Foundation

struct AppData: Codable {
    var version: Int
    var tabs: [TodoTab]
    var activeTabIndex: Int

    enum CodingKeys: String, CodingKey {
        case version, tabs, activeTabIndex
    }

    init(version: Int = 1, tabs: [TodoTab], activeTabIndex: Int = 0) {
        self.version = version
        self.tabs = tabs
        self.activeTabIndex = activeTabIndex
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        tabs = try container.decode([TodoTab].self, forKey: .tabs)
        activeTabIndex = try container.decodeIfPresent(Int.self, forKey: .activeTabIndex) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encode(tabs, forKey: .tabs)
        try container.encode(activeTabIndex, forKey: .activeTabIndex)
    }

    static var defaultData: AppData {
        AppData(tabs: [TodoTab(name: "Main")])
    }
}
