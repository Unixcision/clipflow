import Foundation
import OSLog

enum Log {
    static let subsystem = "com.unixcision.clipflow"
    static let app = Logger(subsystem: subsystem, category: "app")
    static let clipboard = Logger(subsystem: subsystem, category: "clipboard")
    static let hotkeys = Logger(subsystem: subsystem, category: "hotkeys")
    static let screenshot = Logger(subsystem: subsystem, category: "screenshot")
    static let ocr = Logger(subsystem: subsystem, category: "ocr")
}
