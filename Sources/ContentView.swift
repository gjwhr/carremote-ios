import SwiftUI

struct ContentView: View {
    @EnvironmentObject var client: CarClient
    @StateObject private var stream = MjpegStream()
    @State private var showApps = false
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 8) {
            header
            screenPicker
            StreamView(stream: stream)
                .frame(maxHeight: .infinity)
            controls
        }
        .padding(10)
        .background(Color(red: 0.05, green: 0.06, blue: 0.08).ignoresSafeArea())
        .onAppear {
            client.ping()
            stream.start(client.streamURL)
        }
        .onChange(of: client.target) { _ in
            stream.start(client.streamURL)
            client.loadApps()
        }
        .onChange(of: client.base) { _ in
            client.ping()
            stream.start(client.streamURL)
        }
        .sheet(isPresented: $showApps) { AppSheet() }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(client.connected ? Color.green : Color.orange)
                .frame(width: 9, height: 9)
            Text(client.status)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
            Spacer()
            Button {
                client.ping()
                stream.start(client.streamURL)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 40, height: 34)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.08)))
            }
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .frame(width: 40, height: 34)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.08)))
            }
        }
        .foregroundColor(.white)
    }

    private var screenPicker: some View {
        Picker("屏幕", selection: $client.target) {
            ForEach(client.screens) { s in
                Text(s.name).tag(s.id)
            }
        }
        .pickerStyle(.segmented)
    }

    private var controls: some View {
        HStack(spacing: 8) {
            KeyButton(title: "返回", color: Color.white.opacity(0.13)) { client.key(CarKey.back) }
            KeyButton(title: "桌面", color: Color.white.opacity(0.13)) { client.key(CarKey.home) }
            KeyButton(title: "任务", color: Color.white.opacity(0.13)) { client.key(CarKey.recents) }
            KeyButton(title: "音量-", color: Color.white.opacity(0.13)) { client.key(CarKey.volDown) }
            KeyButton(title: "音量+", color: Color.white.opacity(0.13)) { client.key(CarKey.volUp) }
            KeyButton(title: "应用", color: Color(red: 0.16, green: 0.42, blue: 0.9)) { showApps = true }
        }
    }
}

struct KeyButton: View {
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(RoundedRectangle(cornerRadius: 10).fill(color))
                .foregroundColor(.white)
        }
        .buttonStyle(.plain)
    }
}

/// 车机上已安装的应用，点一下直接在目标屏打开
struct AppSheet: View {
    @EnvironmentObject var client: CarClient
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List(client.apps) { app in
                Button {
                    client.launch(app.pkg)
                    dismiss()
                } label: {
                    HStack {
                        Text(app.label).foregroundColor(.primary)
                        Spacer()
                        Text(app.pkg)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("在 \(client.screens.first(where: { $0.id == client.target })?.name ?? "屏幕") 打开")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("刷新") { client.loadApps() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

struct SettingsSheet: View {
    @EnvironmentObject var client: CarClient
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("车机地址")) {
                    TextField("http://192.168.1.100:8899", text: $text)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    Button("保存并连接") {
                        var v = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !v.hasPrefix("http") { v = "http://" + v }
                        client.base = v
                        client.ping()
                    }
                }
                Section(header: Text("状态")) {
                    Text(client.status)
                    Text("屏幕：\(client.screens.map { "\($0.id)=\($0.name)" }.joined(separator: "  "))")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Section(footer: Text("车机上需要跑着提供 /ping /tap /swipe /key /apps /launch /stream 接口的遥控服务。")) {
                    EmptyView()
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear { text = client.base }
        }
    }
}
