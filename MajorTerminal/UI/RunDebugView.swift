import SwiftUI
import WebKit

struct RunDebugView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var mode = 0
    @State private var webLogs: [String] = []
    @State private var reloadTick = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("", selection: $mode) {
                    Text("المعاينة الحية").tag(0)
                    Text("جلسات التشغيل").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if mode == 0 {
                    let html = loadIndexHTML()
                    MTWebPreview(html: html, reloadTick: reloadTick) { log in
                        webLogs.insert(log, at: 0)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(MT.border, lineWidth: 1))
                    .padding(.horizontal)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Console (WKWebView)")
                                .font(MT.mono(10, weight: .bold)).foregroundColor(MT.muted)
                            Spacer()
                            Button("Reload") { reloadTick += 1 }.font(.caption2).foregroundColor(MT.primary)
                            Button("مسح") { webLogs.removeAll() }.font(.caption2).foregroundColor(MT.muted)
                        }
                        ScrollView {
                            Text(webLogs.isEmpty ? "(لا توجد رسائل Console بعد)" : webLogs.joined(separator: "\n"))
                                .font(MT.mono(10))
                                .foregroundColor(MT.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 90)
                    }
                    .padding(10)
                    .mtCard(radius: 10)
                    .padding(.horizontal)
                } else {
                    List(store.runLogs) { r in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(r.command).font(MT.mono(12, weight: .bold)).foregroundColor(MT.primary)
                                Spacer()
                                MTBadge(text: "exit \(r.exitCode)", inverted: r.exitCode == 0)
                            }
                            Text("\(r.environment) • \(r.durationMs)ms")
                                .font(MT.mono(9)).foregroundColor(MT.dim)
                            if !r.stdout.isEmpty {
                                Text(r.stdout).font(MT.mono(11)).foregroundColor(MT.primary)
                            }
                            if !r.stderr.isEmpty {
                                Text(r.stderr).font(MT.mono(11)).foregroundColor(MT.muted)
                            }
                        }
                        .listRowBackground(MT.surface)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .padding(.bottom, 10)
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle("تشغيل / تصحيح / معاينة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } }
            }
        }
    }

    private func loadIndexHTML() -> String {
        guard let p = store.activeProject else { return "<h3>لا يوجد مشروع</h3>" }
        if let txt = try? store.ws.readFile(projectFolder: p.folderName, relativePath: "index.html") {
            return txt
        }
        return "<html><body style='background:#08080a;color:#fff;font-family:monospace;padding:24px;'><h3>لا يوجد ملف index.html في المشروع</h3></body></html>"
    }
}

struct MTWebPreview: UIViewRepresentable {
    let html: String
    let reloadTick: Int
    let onLog: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLog: onLog) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(context.coordinator, name: "mtlog")
        let script = WKUserScript(source: "console.log = function(){ var s = Array.prototype.slice.call(arguments).join(' '); window.webkit.messageHandlers.mtlog.postMessage(s); }; window.onerror = function(m,u,l){ window.webkit.messageHandlers.mtlog.postMessage('ERR L'+l+': '+m); };", injectionTime: .atDocumentStart, forMainFrameOnly: false)
        cfg.userContentController.addUserScript(script)
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isOpaque = false
        wv.backgroundColor = .black
        wv.loadHTMLString(html, baseURL: nil)
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.lastTick != reloadTick {
            context.coordinator.lastTick = reloadTick
            uiView.loadHTMLString(html, baseURL: nil)
        }
    }

    class Coordinator: NSObject, WKScriptMessageHandler {
        let onLog: (String) -> Void
        var lastTick = 0
        init(onLog: @escaping (String) -> Void) { self.onLog = onLog }
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            onLog(String(describing: message.body))
        }
    }
}
