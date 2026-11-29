import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: PanelViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                statusCard
                panelCard
                envCard
                indexCard
                structureCard
                ladderCard
                indsCard
                watchCard
                alertCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(hex: 0x14181F).ignoresSafeArea())
        .onAppear { vm.start() }
        .refreshable { await vm.refresh() }
    }

    // MARK: 卡片

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("数据时间 \(vm.snap.date) \(vm.snap.time) · 每20秒自动刷新")
                .font(.caption).foregroundColor(.dim)
            if let e = vm.lastError {
                Text("拉取失败：\(e)").font(.caption).foregroundColor(.red)
            }
        }
        .cardStyle()
    }

    private var panelCard: some View {
        VStack(spacing: 14) {
            HStack {
                statCell("\(vm.snap.zt)", "涨停", .up)
                statCell("\(vm.snap.dt)", "跌停", .down)
                statCell("\(vm.snap.zb)", "炸板", .primary)
                statCell(vm.snap.seal.map { String(format: "%.1f%%", $0) } ?? "—", "封板率", .primary)
            }
            VStack {
                Text("情绪温度(自建)").font(.caption).foregroundColor(.dim)
                Text(String(format: "%.1f°", vm.snap.temp))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundColor(tempColor(vm.snap.temp))
            }
        }
        .cardStyle()
    }

    /// 接力环境：晋级溢价三件套 + 炸板率（晋级率/平均溢价/修复率基于昨池自算）
    private var envCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("接力环境").font(.callout)
                Spacer()
                Text("对照 \(vm.snap.prevDate) 池").font(.caption2).foregroundColor(.dim)
            }
            HStack {
                statCell(vm.snap.promotion.map { String(format: "%.1f%%", $0) } ?? "—", "晋级率", .primary)
                statCell(vm.snap.avgPremium.map { String(format: "%+.2f%%", $0) } ?? "—", "平均溢价", .primary)
                statCell(vm.snap.zbFixRate.map { String(format: "%.0f%%", $0) } ?? "—", "炸板修复", .primary)
                statCell(String(format: "%.0f%%", vm.snap.zbRate), "炸板率", .primary)
            }
        }
        .cardStyle()
    }

    private var indexCard: some View {
        VStack(spacing: 8) {
            ForEach(vm.snap.indexes) { q in
                HStack {
                    Text(q.name)
                    Spacer()
                    Text("\(q.price) (\(String(format: "%+.2f", q.chg))%)")
                        .foregroundColor(q.chg >= 0 ? .up : .down)
                        .font(.system(.body, design: .rounded))
                }
            }
            if let amt = vm.snap.amountYi {
                Divider().background(Color(hex: 0x2A3140))
                HStack {
                    Text("两市成交额")
                    Spacer()
                    Text(String(format: "%.0f 亿", amt))
                        .font(.system(.body, design: .rounded))
                        .foregroundColor(amt >= 10000 ? .up : .dim)
                }
            }
        }
        .cardStyle()
    }

    /// 市场结构：20cm / 一字 / 最高板 + 监管锚
    private var structureCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("市场结构").font(.callout)
                Spacer()
                if vm.snap.maxLbc >= 5 {
                    Text("监管锚 \(vm.snap.maxLbc)板")
                        .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.purple.opacity(0.25))
                        .foregroundColor(.purple)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
            HStack {
                statCell("\(vm.snap.c20Count)", "20cm涨停", .primary)
                statCell("\(vm.snap.yizhiCount)", "一字板", .primary)
                statCell("\(vm.snap.maxLbc)板", "最高板", .primary)
                statCell("\(vm.snap.top.count)", "高位股(≥3板)", .primary)
            }
            if vm.snap.maxLbc >= 5 {
                Text("⚠️ 连板高度触及监管敏感区，新仓接力性价比下降，以持仓止盈纪律为先")
                    .font(.caption2).foregroundColor(.orange)
            }
        }
        .cardStyle()
    }

    private var ladderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("梯队: " + ladderText)
                .font(.callout)
            ForEach(vm.snap.top) { t in
                HStack {
                    Text("\(t.name)(\(t.code)) \(t.lbc)板")
                    Spacer()
                    Text("封单\(String(format: "%.2f", t.fund))亿")
                        .foregroundColor(.dim).font(.callout)
                }
                .padding(.top, 2)
                Divider().background(Color(hex: 0x2A3140))
            }
        }
        .cardStyle()
    }

    private var indsCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("行业宽度").font(.callout)
            ForEach(Array(vm.snap.inds.enumerated()), id: \.offset) { _, kv in
                HStack {
                    Text(kv.0)
                    Spacer()
                    Text("×\(kv.1)").font(.system(.body, design: .rounded))
                }
                .foregroundColor(.dim)
            }
        }
        .cardStyle()
    }

    private var watchCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("风向标盯盘").font(.callout)
            ForEach(vm.snap.watch) { w in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.name)
                        Text(w.role).font(.caption2).foregroundColor(.dim)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%+.2f%%", w.chg))
                            .foregroundColor(w.chg >= 0 ? .up : .down)
                        if w.sealed {
                            Text(w.zbc > 0 ? "涨停·开板\(w.zbc)次·封单\(String(format: "%.1f", w.fund))亿" : "涨停封死")
                                .font(.caption2).foregroundColor(.orange)
                        }
                    }
                }
                Divider().background(Color(hex: 0x2A3140))
            }
        }
        .cardStyle()
    }

    private var alertCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("警报").font(.callout)
            ForEach(vm.snap.alerts) { a in
                HStack(alignment: .top) {
                    Text(a.level)
                        .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(a.level == "紧急" ? Color.red : Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    Text(a.msg).font(.callout)
                }
                Divider().background(Color(hex: 0x2A3140))
            }
            if vm.snap.alerts.isEmpty {
                Text("无警报").foregroundColor(.dim).font(.callout)
            }
        }
        .cardStyle()
    }

    // MARK: 小部件

    private func statCell(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 26, weight: .bold, design: .rounded)).foregroundColor(color)
            Text(label).font(.caption2).foregroundColor(.dim)
        }
        .frame(maxWidth: .infinity)
    }

    private var ladderText: String {
        vm.snap.ladderDist.sorted { $0.key > $1.key }
            .map { $0.key == 0 ? "首板×\($0.value)" : "\($0.key)板×\($0.value)" }
            .joined(separator: "  ")
    }

    private func tempColor(_ t: Double) -> Color {
        t >= 70 ? .up : (t >= 40 ? .orange : .down)
    }
}

// MARK: - 样式扩展

extension View {
    func cardStyle() -> some View {
        self.padding(14)
            .background(Color(hex: 0x1D2330))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

extension Color {
    init(hex: UInt) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
    static let up = Color(hex: 0xFF5C5C)
    static let down = Color(hex: 0x3DDC84)
    static let dim = Color(hex: 0x8A93A6)
}
