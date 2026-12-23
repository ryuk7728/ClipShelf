import SwiftUI
import UniformTypeIdentifiers
import QuickLookThumbnailing

let root = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("ClipShelf/History")
let board = NSPasteboard.general

class ShelfPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}
final class Shelf: NSObject, NSApplicationDelegate, ObservableObject {
    @Published var clips = [Clip]()
    @Published var hoveringDrop = false
    @Published var paused = false
    @Published var message = ""
    @Published var query = ""
    @Published var preview = false
    @Published var picking = false
    @Published var selection: UUID?

    @Published var shortcutName = UserDefaults.standard.string(forKey:"shortcut") ?? "⌥V"
    @Published var canPaste = false
    let shortcut = Shortcut()
    var origin:NSRunningApplication?
    var results:[Clip] {
        let matches = query.isEmpty ? clips : clips.filter { $0.value.localizedCaseInsensitiveContains(query) || $0.label.localizedCaseInsensitiveContains(query) }
        return matches.filter{$0.pinned == true} + matches.filter{$0.pinned != true}
    }
    var chosen:Clip? {
        let r = results
        return r.first{$0.id == selection} ?? r.first
    }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool) -> Bool {
        if !panel.isVisible { toggle() }
        return true
    }
    func bind(_ name:String) {
        if name == shortcutName && shortcut.ref != nil { return }
        if shortcut.bind(name) { shortcutName = name; message = "" }
        else { message = "Shortcut unavailable"; return }
        icon?.button?.toolTip = "ClipShelf · " + shortcutName
        UserDefaults.standard.set(shortcutName,forKey:"shortcut")
        UserDefaults.standard.set("\(ProcessInfo.processInfo.processIdentifier) \(shortcutName)",forKey:"registeredShortcut")
    }
    func pin(_ clip:Clip) {
        var edited = clip
        edited.pinned = clip.pinned != true
        let saved = edited
        selection = saved.id
        store { a in
            try a.update(saved)
            DispatchQueue.main.async {
                if let i = self.clips.firstIndex(where:{$0.id == saved.id}) { self.clips[i] = saved }
            }
        }
    }
    func closePicker() {
        panel.orderOut(nil)
        preview = false
        origin?.activate(options:[])
        origin = nil
    }
    @objc func picker() {
        guard NSApp.modalWindow == nil else { return }
        if picking && panel.isVisible && panel.isKeyWindow { closePicker(); return }
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != ProcessInfo.processInfo.processIdentifier { origin = front }
        banner?.orderOut(nil)
        preview = false
        picking = true
        query = ""; selection = nil; message = ""
        canPaste = AXIsProcessTrusted() && origin != nil
        panel.setContentSize(NSSize(width:548,height:373))
        if let f = (NSScreen.screens.first{$0.frame.contains(NSEvent.mouseLocation)} ?? NSScreen.main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x:round(f.midX-274), y:round(f.midY-186.5)))
        }
        NSApp.activate(ignoringOtherApps:true)
        let animate = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !panel.isVisible
        panel.alphaValue = animate ? 0.45 : 1
        panel.makeKeyAndOrderFront(nil)
        if animate {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.10
                self.panel.animator().alphaValue = 1
            }
        }
        DispatchQueue.main.async { NotificationCenter.default.post(name:.init("searchPicker"),object:nil) }
    }
    var banner:NSPanel?
    func feedback(_ text:String) {
        banner?.orderOut(nil)
        let label = NSTextField(labelWithString:text)
        label.font = .systemFont(ofSize:13,weight:.semibold)
        label.textColor = NSColor(accent)
        label.sizeToFit()
        let w = ceil(label.frame.width)+36
        let toast = NSPanel(contentRect:NSRect(x:0,y:0,width:w,height:38),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        toast.hidesOnDeactivate = false
        toast.ignoresMouseEvents = true
        toast.isOpaque = false
        toast.backgroundColor = .clear
        toast.level = .floating
        toast.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        toast.contentView = NSHostingView(rootView:Text(text).font(.system(size:13,weight:.semibold)).foregroundColor(accent).frame(width:w,height:38).background(base,in:Capsule()))
        toast.setFrameOrigin(NSPoint(x:round(panel.frame.midX-w/2),y:panel.frame.minY))
        toast.orderFrontRegardless()
        banner = toast
        DispatchQueue.main.asyncAfter(deadline:.now()+1.4) { toast.orderOut(nil) }
    }
    func use(_ c:Clip, paste:Bool = true) {
        copy(c)
        guard message == "Copied", picking else { return }
        let target = origin, change = board.changeCount
        closePicker()
        guard paste, canPaste, let target else { feedback("Copied  ✓   Press ⌘V to paste"); return }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.10) {
            guard board.changeCount == change else { return }
            guard target.isActive, AXIsProcessTrusted() else { self.feedback("Copied  ✓   Press ⌘V to paste"); return }
            for down in [true,false] {
                let event = CGEvent(keyboardEventSource:nil,virtualKey:9,keyDown:down)
                event?.flags = .maskCommand
                event?.postToPid(target.processIdentifier)
            }
        }
    }
    func key(_ e:NSEvent) -> NSEvent? {
        guard panel.isKeyWindow, picking, NSApp.modalWindow == nil else { return e }
        let cmd = e.modifierFlags.contains(.command)
        if let editor = panel.firstResponder as? NSTextView, editor.hasMarkedText() { return e }
        if e.keyCode == 53 { if preview { preview = false } else if query.isEmpty { closePicker() } else { query = "" }; return nil }
        guard let c = chosen else { return e }
        if e.keyCode == 49 && (query.isEmpty || preview || e.modifierFlags.contains(.shift) || selection != nil) {
            if !e.isARepeat { preview.toggle() }
            return nil
        }
        if e.keyCode == 125 || e.keyCode == 126 {
            let items = results
            let i = items.firstIndex{$0.id == c.id} ?? 0
            selection = items[max(0,min(items.count-1,i + (e.keyCode == 125 ? 1 : -1)))].id
        } else if e.keyCode == 36 || e.keyCode == 76 { use(c) }
        else if cmd && e.keyCode == 35 { pin(c) }
        else if cmd && e.keyCode == 51 { remove(c) }
        else if cmd && e.keyCode == 8 {
            if let v = panel.firstResponder as? NSTextView, v.selectedRange().length > 0 { return e }
            use(c,paste:false)
        } else { return e }
        return nil
    }
    var last = board.changeCount
    let queue = DispatchQueue(label:"local.clipshelf.storage",qos:.utility)
    var icon: NSStatusItem!
    var panel: ShelfPanel!
    func applicationDidFinishLaunching(_ notification: Notification) {
        icon = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        icon.button?.image = NSImage(systemSymbolName:"clipboard",accessibilityDescription:"ClipShelf")
        icon.button?.toolTip = "ClipShelf · Clipboard history"
        icon.button?.target = self
        icon.button?.action = #selector(toggle)
        panel = ShelfPanel(contentRect:NSRect(x:0,y:0,width:352,height:486),styleMask:[.borderless],backing:.buffered,defer:false)
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        let host = NSHostingView(rootView:Content(model:self))
        host.sizingOptions = []
        panel.contentView = host
        NotificationCenter.default.addObserver(forName:NSText.didBeginEditingNotification, object:nil, queue:.main) { [weak self] event in
            guard let editor = event.object as? NSTextView, editor.window === self?.panel else { return }
            editor.insertionPointColor = .labelColor
            editor.selectedTextAttributes = [.backgroundColor:NSColor.labelColor.withAlphaComponent(0.20)]
        }
        store { a in
            let saved = try a.load()
            DispatchQueue.main.async { self.clips = saved }
        }
        NotificationCenter.default.addObserver(self,selector:#selector(picker),name:.init("openPicker"),object:nil)
        bind(shortcutName)
        icon.button?.toolTip = "ClipShelf · " + shortcutName
        NSEvent.addLocalMonitorForEvents(matching:.keyDown) { self.key($0) }
        NotificationCenter.default.addObserver(forName:NSApplication.didResignActiveNotification,object:NSApp,queue:.main) { [weak self] _ in
            guard let self, self.picking, NSApp.modalWindow == nil else { return }
            self.panel.orderOut(nil)
            self.origin = nil
        }
        if message == "Shortcut unavailable" || !CommandLine.arguments.contains("--background") { toggle() }
        Timer.scheduledTimer(withTimeInterval:0.25,repeats:true) { _ in
            let n = board.changeCount
            if n != self.last {
                self.last = n
                if !self.paused { self.capture(board) }
            }
        }
    }
    @objc func toggle() {
        panel.alphaValue = 1
        if panel.isVisible && !picking { panel.orderOut(nil); return }
        preview = false; picking = false; query = ""; origin = nil
        panel.setContentSize(NSSize(width:352,height:486))
        let screen = icon.button?.window?.screen ?? NSScreen.main
        if let f = screen?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x:max(f.minX, f.maxX - panel.frame.width - 14),
                                                 y:f.maxY - 10))
        }
        NSApp.activate(ignoringOtherApps:true)
        panel.makeKeyAndOrderFront(nil)
    }
    func store(_ action:@escaping (Archive)throws->Void) {
        queue.async {
            do { try action(Archive(root)) }
            catch { DispatchQueue.main.async { self.message = error.localizedDescription } }
        }
    }
    func add(_ save:@escaping (Archive)throws->Clip) {
        store { a in
            let c = try save(a)
            DispatchQueue.main.async { self.clips.insert(c,at:0); self.message = "" }
        }
    }
    func capture(_ pb:NSPasteboard) {
        let hidden = ["org.nspasteboard.ConcealedType","org.nspasteboard.TransientType","org.nspasteboard.AutoGeneratedType","com.agilebits.onepassword"]
        guard !(pb.types ?? []).contains(where:{ hidden.contains($0.rawValue) }) else { return }
        for item in pb.pasteboardItems ?? [] {
            if let s = item.string(forType:.fileURL),let u = URL(string:s),u.isFileURL {
                if !u.standardizedFileURL.path.hasPrefix(root.path+"/") { add { try $0.save(file:u) } }
                continue
            }
            var saved = false
            for t in [.png] + item.types {
                guard item.types.contains(t), let type = UTType(t.rawValue),
                      type.conforms(to:.movie) || type.conforms(to:.image),
                      let data = item.data(forType:t), !data.isEmpty else { continue }
                add { try $0.save(data:data,type:type) }
                saved = true
                break
            }
            if !saved, let s = item.string(forType:.string) ?? item.string(forType:.URL), !s.isEmpty {
                add { try $0.save(text:s) }
            }
        }
    }
    func copy(_ c:Clip) {
        let item = NSPasteboardItem()
        if c.kind == "Text" { item.setString(c.value,forType:.string) }
        else {
            let url = c.url(root)
            guard FileManager.default.fileExists(atPath:url.path) else { message = "File unavailable"; return }
            item.setString(url.absoluteString,forType:.fileURL)
            if c.kind == "Image",let image = NSImage(contentsOf:url),let data = image.tiffRepresentation {
                item.setData(data,forType:.tiff)
            }
        }
        board.clearContents()
        message = board.writeObjects([item]) ? "Copied" : "Copy failed"
        if !picking && message == "Copied" {
            message = "Copied ✓"
            DispatchQueue.main.asyncAfter(deadline:.now()+1.2) { if self.message == "Copied ✓" { self.message = "" } }
        }
        last = board.changeCount
    }
    func remove(_ c:Clip) {
        store { a in
            try a.remove(c)
            DispatchQueue.main.async { self.clips.removeAll { $0.id == c.id } }
        }
    }
    func clear(all:Bool) {
        let alert = NSAlert()
        alert.messageText = all ? "Clear all clipboard history?" : "Clear unpinned items?"
        alert.informativeText = "This permanently removes archived copies, including images and videos. Original files and the system clipboard are unchanged."
        alert.addButton(withTitle:"Cancel")
        alert.addButton(withTitle:"Clear")
        if alert.runModal() == .alertSecondButtonReturn {
            store { a in
                for c in try a.load() where all || c.pinned != true {
                    try a.remove(c)
                    DispatchQueue.main.async { self.clips.removeAll { $0.id == c.id } }
                }
            }
            query = ""
            message = ""
        }
    }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        queue.async { DispatchQueue.main.async { sender.reply(toApplicationShouldTerminate:true) } }
        return .terminateLater
    }
}

class DropView:NSView {
    var shelf:Shelf!
    override func draggingEntered(_ sender:NSDraggingInfo)->NSDragOperation { shelf.hoveringDrop = true; return .copy }
    override func draggingExited(_ sender:NSDraggingInfo?) { shelf.hoveringDrop = false }
    override func performDragOperation(_ sender:NSDraggingInfo)->Bool {
        shelf.hoveringDrop = false
        shelf.capture(sender.draggingPasteboard)
        return true
    }
}
struct Target:NSViewRepresentable {
    let shelf:Shelf
    func makeNSView(context:Context)->DropView {
        let v = DropView()
        v.shelf = shelf
        v.registerForDraggedTypes([.fileURL,.string,.png,.tiff,.URL,.init("public.jpeg"),.init("public.movie"),.init("public.mpeg-4"),.init("com.apple.quicktime-movie")])
        return v
    }
    func updateNSView(_ v:DropView,context:Context) {}
}
let base = Color(nsColor:.windowBackgroundColor), raised = Color.clear
let muted = Color.secondary, accent = Color.primary
extension Clip {
    var label:String {
        if kind == "Text" && (value.hasPrefix("https://") || value.hasPrefix("http://")) && !value.contains(where:{$0.isWhitespace}) { return "Link" }
        return kind
    }
    var age:String {
        let m = max(0,Int(-date.timeIntervalSinceNow / 60))
        return m == 0 ? "now" : m < 60 ? "\(m)m" : m < 1440 ? "\(m/60)h" : "\(m/1440)d"
    }
}
struct Thumb:View {
    let clip:Clip
    let size:CGFloat
    @State var preview:NSImage?
    var body:some View {
        ZStack {
            if let preview { Image(nsImage:preview).resizable().scaledToFit() }
            else { Image(systemName:["Image":"photo","Video":"film","Text":"text.alignleft","Link":"link"][clip.label] ?? "doc").foregroundColor(muted) }
        }.frame(width:size,height:size).background(raised,in:RoundedRectangle(cornerRadius:6)).clipShape(RoundedRectangle(cornerRadius:6))
        .task(id:clip.id) {
            preview = nil
            guard ["Image","Video"].contains(clip.kind) else { return }
            let r = QLThumbnailGenerator.Request(fileAt:clip.url(root),size:CGSize(width:size,height:size),scale:2,representationTypes:.thumbnail)
            preview = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for:r).nsImage
        }
    }
}
struct Surface:NSViewRepresentable {
    func makeNSView(context:Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.blendingMode = .behindWindow
        v.material = .popover
        v.state = .active
        return v
    }
    func updateNSView(_ v:NSVisualEffectView,context:Context) {}
}
struct Entry:View {
    let model:Shelf
    let clip:Clip
    let active:Bool
    @State var hover = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        HStack(spacing:13) {
            Thumb(clip:clip,size:22).font(.system(size:16))
            Text(clip.title.trimmingCharacters(in:.whitespacesAndNewlines)).lineLimit(1)
                .font(.system(size:model.picking ? 15:13,weight:active ? .medium:.regular))
            Spacer(minLength:2)
            if clip.pinned == true { Image(systemName:"pin.fill").font(.caption).foregroundStyle(.secondary) }
            TimelineView(.periodic(from:.now,by:60)) { _ in
                Text(clip.age).font(.system(size:12)).monospacedDigit().foregroundStyle(.secondary)
            }
        }.padding(.horizontal,12).frame(height:42)
        .background(Color.primary.opacity(active ? 0.105:hover ? 0.055:0),in:RoundedRectangle(cornerRadius:11))
        .animation(reduce ? nil:.easeOut(duration:0.085),value:active)
        .contentShape(Rectangle()).onHover { hover = $0 }
        .onTapGesture { model.use(clip) }
        .contextMenu {
            Button("Copy") {model.use(clip,paste:false)}
            if model.picking { Button("Preview") {model.selection = clip.id; model.preview = true} }
            Button(clip.pinned == true ? "Unpin":"Pin") {model.pin(clip)}
            Divider()
            Button("Delete",role:.destructive) {model.remove(clip)}
        }
        .onDrag {
            if clip.kind == "Text" { return NSItemProvider(object:clip.value as NSString) }
            let url = clip.url(root)
            let provider = NSItemProvider(object:url as NSURL)
            if clip.kind == "Image",let image = NSImage(contentsOf:url) { provider.registerObject(image,visibility:.all) }
            return provider
        }
    }
}
struct Content:View {
    @ObservedObject var model:Shelf
    @FocusState var focused:Bool
    var wide:Bool { model.picking }
    var line:some View { Color.primary.opacity(0.12).frame(height:0.5) }
    var menu:some View {
        Menu {
            if !wide { Button("Open centered picker") { model.picker() } }
            Menu("Keyboard shortcut") {
                ForEach(["⌥V","⌃⌥V","Off"],id:\.self) { key in
                    Button((key == model.shortcutName ? "✓  ":"")+key) { model.bind(key) }
                }
            }
            Button("Enable direct paste…") {
                if !AXIsProcessTrusted() {
                    let options = ["AXTrustedCheckOptionPrompt":true] as CFDictionary
                    _ = AXIsProcessTrustedWithOptions(options)
                }
                if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(url) }
            }
            Divider()
            Button(model.paused ? "Resume capture":"Pause capture") {model.paused.toggle()}
            Button("Save current clipboard") {model.capture(board)}
            Button("Clear unpinned…") {model.clear(all:false)}
            Button("Clear all history…") {model.clear(all:true)}
            Divider()
            Button("Quit ClipShelf") {NSApp.terminate(nil)}
        } label:{Image(systemName:"ellipsis.circle")}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
    }
    @Environment(\.accessibilityReduceMotion) var reduce
    var header:some View {
        HStack(spacing:12) {
            Image(systemName:"magnifyingglass").font(.system(size:wide ? 20:16,weight:.medium)).foregroundStyle(.secondary)
            TextField("",text:$model.query).textFieldStyle(.plain).focused($focused)
                .font(.system(size:wide ? 21:16)).accessibilityLabel("Search clipboard")
                .overlay(alignment:.leading) {
                    if model.query.isEmpty {
                        Text("Search clipboard").font(.system(size:wide ? 21:16)).foregroundStyle(.secondary).padding(.leading,3).allowsHitTesting(false)
                    }
                }
            if !model.query.isEmpty { Button {model.query = ""} label:{ Image(systemName:"xmark.circle.fill") } }
            menu.font(.system(size:18)).foregroundStyle(.secondary)
            if !wide { Button {model.toggle()} label:{ Image(systemName:"xmark") } }
        }.padding(.horizontal,wide ? 20:16).frame(height:wide ? 60:50)
    }
    var list:some View {
        let rows = model.results
        let selected = model.selection.flatMap { id in rows.first{$0.id == id}?.id } ?? rows.first?.id
        return ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment:.leading,spacing:2) {
                    ForEach([true,false],id:\.self) { pin in
                        let group = rows.filter { ($0.pinned == true) == pin }
                        if !group.isEmpty {
                            Text(pin ? "Pinned":"Recent").font(.system(size:12,weight:.semibold)).foregroundColor(muted).padding(.leading,10).frame(height:24)
                            ForEach(group) { c in
                                Entry(model:model,clip:c,active:wide && selected == c.id).id(c.id)
                            }
                        }
                    }
                }.padding(10)
            }.overlay {
                if rows.isEmpty { Text(model.clips.isEmpty ? "Copy something to get started":"No matches").foregroundColor(muted) }
            }.onAppear {
                if let id = model.selection { reader.scrollTo(id) }
            }.onChange(of:selected) { id in if let id {reader.scrollTo(id)} }
        }
    }
    @ViewBuilder func detail(_ c:Clip) -> some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(c.label).fontWeight(.semibold)
                Spacer()
                Text(c.date,style:.time)
            }.font(.system(size:12)).foregroundColor(muted)
            if c.kind == "Text" {
                ScrollView {
                    Text(c.value).font(.system(size:14)).lineSpacing(4).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)
                }
                Text("\(c.value.count) characters").font(.caption).foregroundColor(muted)
            } else {
                Spacer()
                Thumb(clip:c,size:155).frame(maxWidth:.infinity)
                Text(c.title).lineLimit(1).frame(maxWidth:.infinity)
                Spacer()
            }
        }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).id(c.id)
    }
    func keycap(_ name:String)->some View {
        Text(name).font(.system(size:11,weight:.medium)).padding(.horizontal,5).frame(minWidth:22,minHeight:18).background(.primary.opacity(0.075),in:RoundedRectangle(cornerRadius:4))
    }
    var footer:some View {
        HStack(spacing:16) {
            if !model.message.isEmpty {Text(model.message).lineLimit(1).help(model.message)}
            else if model.paused {Label("Paused",systemImage:"pause.circle")}
            else {Label("ClipShelf",systemImage:"clipboard")}
            Spacer()
            if wide, let c = model.chosen {
                Button {model.preview.toggle()} label:{
                    HStack(spacing:5){Text(model.preview ? "Back":"Preview");keycap(model.query.isEmpty || model.preview || model.selection != nil ? "Space":"⇧Space")}
                }
                Button {model.use(c)} label:{
                    HStack(spacing:6){Text(model.canPaste ? "Paste":"Copy").fontWeight(.medium);keycap("↩")}
                }.help(model.canPaste ? "Paste in the previous app":"Copy and close, then press ⌘V. Enable direct paste in the menu.")
            } else if !wide {
                Button {model.picker()} label:{HStack{Text("Open picker");if model.shortcutName != "Off" {keycap(model.shortcutName)}}}
            }
        }.font(.system(size:12)).foregroundStyle(.secondary).padding(.horizontal,18).frame(height:42)
    }
    var body:some View {
        VStack(spacing:0) {
            header
            line
            if !wide {
                Label("Drop text, images or videos",systemImage:"square.and.arrow.down")
                    .frame(maxWidth:.infinity,minHeight:38).foregroundStyle(.secondary)
                    .background(.primary.opacity(model.hoveringDrop ? 0.13:0.04),in:RoundedRectangle(cornerRadius:10))
                    .overlay(Target(shelf:model)).padding(.horizontal,16).padding(.top,8)
            }
            ZStack {
                if wide, model.preview, let c = model.chosen { detail(c).transition(.opacity) }
                else { list.transition(.opacity) }
            }.frame(maxWidth:.infinity,maxHeight:.infinity).clipped()
             .animation(reduce ? nil:.easeInOut(duration:0.12),value:model.preview)
            line
            footer
        }.buttonStyle(.plain)
        .frame(width:wide ? 548:352,height:wide ? 373:486)
        .tint(.primary)
        .background(Color(nsColor:.windowBackgroundColor).opacity(0.74))
        .background(Surface())
        .clipShape(RoundedRectangle(cornerRadius:wide ? 23:19,style:.continuous))
        .overlay(RoundedRectangle(cornerRadius:wide ? 23:19,style:.continuous).strokeBorder(.primary.opacity(0.16),lineWidth:0.5))
        .onReceive(NotificationCenter.default.publisher(for:.init("searchPicker"))) { _ in focused = true }
        .onChange(of:wide){ focused = $0 }
        .onChange(of:model.query){ _ in model.preview = false; model.selection = nil }

    }
}
let app = NSApplication.shared
let shelf = Shelf()
app.delegate = shelf
app.setActivationPolicy(.accessory)
app.run()
