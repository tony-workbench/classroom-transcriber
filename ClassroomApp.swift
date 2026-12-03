import Cocoa
import UniformTypeIdentifiers

let fm = FileManager.default
let root = Bundle.main.bundleURL.resolvingSymlinksInPath().deletingLastPathComponent()
let python = root.appendingPathComponent(".venv/bin/python")
let script = root.appendingPathComponent("pipeline.py")

func outputDirectory(_ file: URL) throws -> URL {
    let base = file.deletingLastPathComponent().appendingPathComponent("Transcribe", isDirectory: true)
    try fm.createDirectory(at: base, withIntermediateDirectories: true)
    let suffix = String(UUID().uuidString.prefix(8))
    let dest = base.appendingPathComponent(file.deletingPathExtension().lastPathComponent + "-" + suffix, isDirectory: true)
    try fm.createDirectory(at: dest, withIntermediateDirectories: false)
    return dest
}

final class AudioDropView: NSView {
    var onFile: ((URL) -> Void)?
    override init(frame: NSRect) { super.init(frame: frame); registerForDraggedTypes([.fileURL]); wantsLayer = true; layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor; layer?.cornerRadius = 8; layer?.borderWidth = 1; layer?.borderColor = NSColor.separatorColor.cgColor }
    required init?(coder: NSCoder) { fatalError("Not implemented") }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses:[NSURL.self], options:[.urlReadingFileURLsOnly:true]) as? [URL], urls.count == 1, ["m4a","mp3","wav","aac","mp4"].contains(urls[0].pathExtension.lowercased()) else { return [] }
        return .copy
    }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses:[NSURL.self], options:[.urlReadingFileURLsOnly:true]) as? [URL], urls.count == 1, ["m4a","mp3","wav","aac","mp4"].contains(urls[0].pathExtension.lowercased()) else { return false }
        onFile?(urls[0]); return true
    }
}

final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var fileLabel = NSTextField(wrappingLabelWithString: "No recording selected")
    var status = NSTextField(wrappingLabelWithString: "Ready")
    var selectButton = NSButton(title: "Choose Recording", target: nil, action: nil)
    var folderButton = NSButton(title: "Choose Folder", target: nil, action: nil)
    var show = NSButton(title: "Open Results Folder", target: nil, action: nil)
    var selectedMode = "--summary"
    var dropView = AudioDropView(frame: NSRect(x:0,y:0,width:570,height:52))
    var progress = NSProgressIndicator()
    var file: URL?
    var result: URL?
    var process: Process?
    let supported = ["m4a", "mp3", "wav", "aac", "mp4"]
    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0,y: 0,width: 660,height: 480), styleMask: [.titled,.closable,.miniaturizable], backing: .buffered, defer: false)
        window.title = "Classroom Transcriber"; window.center(); window.delegate = self
        let title = NSTextField(labelWithString: "Classroom Transcriber")
        title.font = .systemFont(ofSize: 25, weight: .semibold)
        let subtitle = NSTextField(wrappingLabelWithString: "Choose an English recording, then choose how to process it. Results are saved in the Transcribe subfolder next to the recording.")
        subtitle.textColor = .secondaryLabelColor
        fileLabel.lineBreakMode = .byTruncatingMiddle
        status.textColor = .secondaryLabelColor
        selectButton.target=self; selectButton.action=#selector(chooseFile)
        folderButton.target=self; folderButton.action=#selector(chooseFolder)
        show.target=self; show.action=#selector(showResult); show.isEnabled=false
        progress.style = .bar; progress.isIndeterminate=true; progress.isDisplayedWhenStopped=false
        dropView.onFile = { [weak self] url in guard self?.process == nil else { return }; self?.select(url) }
        let dropLabel=NSTextField(labelWithString:"Drop a recording here")
        dropLabel.textColor = .secondaryLabelColor; dropLabel.alignment = .center; dropLabel.translatesAutoresizingMaskIntoConstraints=false
        dropView.addSubview(dropLabel)
        NSLayoutConstraint.activate([dropLabel.centerXAnchor.constraint(equalTo:dropView.centerXAnchor),dropLabel.centerYAnchor.constraint(equalTo:dropView.centerYAnchor),dropView.widthAnchor.constraint(equalToConstant:570),dropView.heightAnchor.constraint(equalToConstant:52)])
        let row = NSStackView(views:[selectButton,folderButton]); row.orientation = .horizontal; row.spacing=12
        let actions = NSStackView(views:[show]); actions.orientation = .horizontal; actions.spacing=12
        let stack = NSStackView(views:[title,subtitle,dropView,row,fileLabel,actions,progress,status]); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing=18; stack.translatesAutoresizingMaskIntoConstraints=false
        window.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:window.contentView!.leadingAnchor,constant:30),stack.trailingAnchor.constraint(equalTo:window.contentView!.trailingAnchor,constant:-30),stack.topAnchor.constraint(equalTo:window.contentView!.topAnchor,constant:28), progress.widthAnchor.constraint(equalToConstant:570)])
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps:true)
    }
    func select(_ url: URL) {
        let choice=NSAlert(); choice.messageText="Choose Processing Mode"; choice.informativeText="Recording: \(url.lastPathComponent)\n\nTranscribe only is fastest; Full processing adds word alignment and speaker labels."
        choice.addButton(withTitle:"Transcribe Only"); choice.addButton(withTitle:"Transcribe + Summary"); choice.addButton(withTitle:"Full Processing"); choice.addButton(withTitle:"Cancel")
        switch choice.runModal() {
        case .alertFirstButtonReturn: selectedMode="--transcribe-only"
        case .alertSecondButtonReturn: selectedMode="--summary"
        case .alertThirdButtonReturn: selectedMode="--full"
        default: return
        }
        file=url; fileLabel.stringValue="Recording: \(url.path)"; run()
    }
    @objc func chooseFile() {
        let panel=NSOpenPanel(); panel.title="Choose an English Recording"; panel.canChooseDirectories=false; panel.canChooseFiles=true; panel.allowsMultipleSelection=false
        panel.allowedContentTypes=supported.compactMap { UTType(filenameExtension:$0) }
        if panel.runModal() == .OK, let url=panel.url { select(url) }
    }
    @objc func chooseFolder() {
        let panel=NSOpenPanel(); panel.title="Choose a Folder with Recordings"; panel.canChooseDirectories=true; panel.canChooseFiles=false
        guard panel.runModal() == .OK, let folder=panel.url else { return }
        let urls=(try? fm.contentsOfDirectory(at:folder, includingPropertiesForKeys:[.isRegularFileKey], options:[.skipsHiddenFiles])) ?? []
        let candidates=urls.filter { supported.contains($0.pathExtension.lowercased()) && ((try? $0.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile) == true) }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        if candidates.isEmpty { let a=NSAlert(); a.messageText="No supported recordings in this folder"; a.informativeText="Add M4A, WAV, MP3, AAC or MP4 files and try again."; a.runModal(); return }
        let alert=NSAlert(); alert.messageText="Choose a Recording"; alert.informativeText="\(candidates.count) supported recordings in \(folder.lastPathComponent)."; alert.addButton(withTitle:"Choose"); alert.addButton(withTitle:"Cancel")
        let popup=NSPopUpButton(frame:NSRect(x:0,y:0,width:440,height:26)); popup.addItems(withTitles:candidates.map{$0.lastPathComponent}); alert.accessoryView=popup
        if alert.runModal() == .alertFirstButtonReturn { select(candidates[popup.indexOfSelectedItem]) }
    }
    func run() {
        guard let audio=file else { return }
        guard fm.isExecutableFile(atPath: python.path) else { status.stringValue="Setup is incomplete. Run setup.command in the project folder first."; return }
        do {
            let dest=try outputDirectory(audio); result=dest
            let mode = selectedMode
            let includeSummary = mode != "--transcribe-only"
            let task=Process(); task.executableURL=python; task.arguments=["-u",script.path,audio.path,dest.path,mode]
            let pipe=Pipe(); task.standardOutput=pipe; task.standardError=pipe
            let logURL=dest.appendingPathComponent("processing-log.txt")
            fm.createFile(atPath:logURL.path, contents:nil)
            let log=try FileHandle(forWritingTo:logURL)
            pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
                let data=h.availableData; if data.isEmpty { h.readabilityHandler=nil; return }
                try? log.write(contentsOf:data)
                let text=String(decoding:data,as:UTF8.self)
                let message: String?
                if text.contains("Detecting speech") { message="Detecting speech segments…" }
                else if let range = text.range(of: #"GPU transcription: (\d+)/(\d+)"#, options: .regularExpression) {
                    let counts = text[range].replacingOccurrences(of: "GPU transcription: ", with: "")
                    message = "Transcribing speech segments on the GPU: \(counts)"
                }
                else if text.contains("Transcribing speech using Apple GPU") { message="Transcribing the recording on Apple GPU…" }
                else if text.contains("Aligning words") { message="Aligning words and timestamps…" }
                else if text.contains("Detecting speakers") { message="Identifying speakers…" }
                else if let range = text.range(of: #"Summarizing part (\d+)/(\d+)"#, options: .regularExpression) {
                    let counts = text[range].replacingOccurrences(of: "Summarizing part ", with: "")
                    message = "Summarizing sections: \(counts)"
                }
                else if text.contains("Combining notes") { message="Combining the lecture summary…" }
                else if text.contains("Starting local summary") { message="Preparing the lecture summary…" }
                else { message=nil }
                if let message=message { DispatchQueue.main.async { self?.status.stringValue=message } }
            }
            task.terminationHandler = { [weak self] p in DispatchQueue.main.async {
                guard let self=self else { return }
                self.process=nil; self.progress.stopAnimation(nil); self.selectButton.isEnabled=true; self.folderButton.isEnabled=true
                if p.terminationStatus == 0 {
                    self.status.stringValue = includeSummary ? "Transcription and summary complete. Click “Open Results Folder” to view them." : "Transcription complete. Click “Open Results Folder” to view them."; self.show.isEnabled=true
                } else if p.terminationStatus == 2 { self.status.stringValue="Transcription finished, but the summary failed. The transcript was kept; open the results folder to see the log."; self.show.isEnabled=true } else { self.status.stringValue="Transcription failed (code \(p.terminationStatus)). Open the results folder to see the log."; self.show.isEnabled=true }
            }}
            try task.run(); process=task; selectButton.isEnabled=false; folderButton.isEnabled=false; show.isEnabled=false; progress.startAnimation(nil); status.stringValue="Reading recording…"
        } catch { status.stringValue="Could not start: \(error.localizedDescription)" }
    }
    @objc func showResult() { if let result=result { NSWorkspace.shared.open(result) } }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if process != nil { let a=NSAlert(); a.messageText="Transcription is still running"; a.informativeText="Wait for transcription to finish before closing the app."; a.addButton(withTitle:"Keep Waiting"); a.runModal(); return false }
        return true
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if process != nil { let a=NSAlert(); a.messageText="Transcription is still running"; a.informativeText="Wait for transcription to finish before quitting."; a.addButton(withTitle:"Keep Waiting"); a.runModal(); return .terminateCancel }
        return .terminateNow
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool { true }
}

if CommandLine.arguments.count >= 3 && CommandLine.arguments[1] == "--self-test" {
    let audio=URL(fileURLWithPath:CommandLine.arguments[2]); let dest=try outputDirectory(audio)
    let p=Process(); p.executableURL=python; p.arguments=["-u",script.path,audio.path,dest.path] + Array(CommandLine.arguments.dropFirst(3)); try p.run(); p.waitUntilExit(); print("RESULT_DIR=\(dest.path)"); exit(p.terminationStatus)
}
let app=NSApplication.shared; let delegate=Controller(); app.delegate=delegate; app.setActivationPolicy(.regular); app.run()
