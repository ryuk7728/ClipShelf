import Carbon
import AppKit

final class Shortcut {
    var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,_,_ in
            DispatchQueue.main.async { NotificationCenter.default.post(name: .init("openPicker"),object:nil) }
            return noErr
        },1,&type,nil,&handler)
    }
    func bind(_ name:String) -> Bool {
        guard handler != nil else { return false }
        if name == "Off" {
            if let ref { UnregisterEventHotKey(ref); self.ref = nil }
            return true
        }
        var next: EventHotKeyRef?
        let mods = name == "⌃⌥V" ? controlKey | optionKey : optionKey
        guard RegisterEventHotKey(UInt32(kVK_ANSI_V),UInt32(mods),EventHotKeyID(signature:0x434C4950,id:1),GetApplicationEventTarget(),0,&next) == noErr, let next else { return false }
        if let ref { UnregisterEventHotKey(ref) }
        ref = next
        return true
    }
}
