// 플랫폼 키 코드 -> 웹 KeyboardEvent 의 key / code 변환
import Foundation

enum KeyMap {
    private static let named: [String: String] = [
        "Enter": "Enter", "Escape": "Escape", "Backspace": "Backspace", "Tab": "Tab", "Space": " ", "Delete": "Delete",
        "Home": "Home", "End": "End", "PageUp": "PageUp", "PageDown": "PageDown",
        "ArrowLeft": "ArrowLeft", "ArrowRight": "ArrowRight", "ArrowUp": "ArrowUp", "ArrowDown": "ArrowDown",
        "ShiftLeft": "Shift", "ShiftRight": "Shift", "ControlLeft": "Control", "ControlRight": "Control",
        "AltLeft": "Alt", "AltRight": "Alt", "MetaLeft": "Meta", "MetaRight": "Meta", "CapsLock": "CapsLock",
        "NumpadEnter": "Enter",
    ]
    private static let plain: [String: String] = [
        "Minus": "-", "Equal": "=", "BracketLeft": "[", "BracketRight": "]", "Backslash": "\\", "Semicolon": ";", "Quote": "'",
        "Backquote": "`", "Comma": ",", "Period": ".", "Slash": "/",
        "NumpadDivide": "/", "NumpadMultiply": "*", "NumpadSubtract": "-", "NumpadAdd": "+", "NumpadDecimal": ".", "NumpadEqual": "=",
    ]
    private static let shifted: [String: String] = [
        "-": "_", "=": "+", "[": "{", "]": "}", "\\": "|", ";": ":", "'": "\"", "`": "~", ",": "<", ".": ">", "/": "?",
        "1": "!", "2": "@", "3": "#", "4": "$", "5": "%", "6": "^", "7": "&", "8": "*", "9": "(", "0": ")",
    ]
    private static func keyFor(_ code: String, _ chars: String, _ shift: Bool) -> String {
        if let n = named[code] { return n }
        if code.hasPrefix("F"), Int(code.dropFirst()) != nil { return code }
        var base: String
        if code.hasPrefix("Key") { base = String(code.dropFirst(3)).lowercased() }
        else if code.hasPrefix("Digit") { base = String(code.dropFirst(5)) }
        else if code.hasPrefix("Numpad"), let d = Int(code.dropFirst(6)) { return String(d) }
        else if let p = plain[code] { base = p }
        else { return chars.isEmpty ? code : chars }
        if shift { if let s = shifted[base] { return s }; return base.uppercased() }
        return base
    }
    private static let mac: [Int: String] = [
        0: "KeyA", 1: "KeyS", 2: "KeyD", 3: "KeyF", 4: "KeyH", 5: "KeyG", 6: "KeyZ", 7: "KeyX", 8: "KeyC", 9: "KeyV", 11: "KeyB", 12: "KeyQ", 13: "KeyW",
        14: "KeyE", 15: "KeyR", 16: "KeyY", 17: "KeyT", 18: "Digit1", 19: "Digit2", 20: "Digit3", 21: "Digit4", 22: "Digit6", 23: "Digit5", 24: "Equal",
        25: "Digit9", 26: "Digit7", 27: "Minus", 28: "Digit8", 29: "Digit0", 30: "BracketRight", 31: "KeyO", 32: "KeyU", 33: "BracketLeft", 34: "KeyI",
        35: "KeyP", 36: "Enter", 37: "KeyL", 38: "KeyJ", 39: "Quote", 40: "KeyK", 41: "Semicolon", 42: "Backslash", 43: "Comma", 44: "Slash", 45: "KeyN",
        46: "KeyM", 47: "Period", 48: "Tab", 49: "Space", 50: "Backquote", 51: "Backspace", 53: "Escape", 55: "MetaLeft", 56: "ShiftLeft", 57: "CapsLock",
        58: "AltLeft", 59: "ControlLeft", 60: "ShiftRight", 61: "AltRight", 62: "ControlRight",
        96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11", 109: "F10", 111: "F12", 115: "Home", 116: "PageUp", 117: "Delete",
        118: "F4", 119: "End", 120: "F2", 121: "PageDown", 122: "F1", 123: "ArrowLeft", 124: "ArrowRight", 125: "ArrowDown", 126: "ArrowUp",
        65: "NumpadDecimal", 67: "NumpadMultiply", 69: "NumpadAdd", 75: "NumpadDivide", 76: "NumpadEnter", 78: "NumpadSubtract", 81: "NumpadEqual",
        82: "Numpad0", 83: "Numpad1", 84: "Numpad2", 85: "Numpad3", 86: "Numpad4", 87: "Numpad5", 88: "Numpad6", 89: "Numpad7", 91: "Numpad8", 92: "Numpad9",
    ]
    static func fromMac(_ chars: String, _ keyCode: Int, shift: Bool) -> (key: String, code: String) {
        let code = mac[keyCode] ?? "Unidentified"
        return (keyFor(code, chars, shift), code)
    }
    /// USB HID 키보드 사용 코드 (iOS UIKeyboardHIDUsage.rawValue)
    static func fromHID(_ chars: String, _ u: Int, shift: Bool) -> (key: String, code: String) {
        var code = "Unidentified"
        switch u {
        case 4...29: code = "Key" + String(UnicodeScalar(UInt8(65 + u - 4)))
        case 30...38: code = "Digit" + String(u - 29)
        case 39: code = "Digit0"
        case 40: code = "Enter"; case 41: code = "Escape"; case 42: code = "Backspace"; case 43: code = "Tab"; case 44: code = "Space"
        case 45: code = "Minus"; case 46: code = "Equal"; case 47: code = "BracketLeft"; case 48: code = "BracketRight"; case 49: code = "Backslash"
        case 51: code = "Semicolon"; case 52: code = "Quote"; case 53: code = "Backquote"; case 54: code = "Comma"; case 55: code = "Period"; case 56: code = "Slash"
        case 57: code = "CapsLock"
        case 58...69: code = "F" + String(u - 57)
        case 74: code = "Home"; case 75: code = "PageUp"; case 76: code = "Delete"; case 77: code = "End"; case 78: code = "PageDown"
        case 79: code = "ArrowRight"; case 80: code = "ArrowLeft"; case 81: code = "ArrowDown"; case 82: code = "ArrowUp"
        case 84: code = "NumpadDivide"; case 85: code = "NumpadMultiply"; case 86: code = "NumpadSubtract"; case 87: code = "NumpadAdd"; case 88: code = "NumpadEnter"
        case 89...97: code = "Numpad" + String(u - 88)
        case 98: code = "Numpad0"; case 99: code = "NumpadDecimal"
        case 224: code = "ControlLeft"; case 225: code = "ShiftLeft"; case 226: code = "AltLeft"; case 227: code = "MetaLeft"
        case 228: code = "ControlRight"; case 229: code = "ShiftRight"; case 230: code = "AltRight"; case 231: code = "MetaRight"
        default: break
        }
        return (keyFor(code, chars, shift), code)
    }
}
