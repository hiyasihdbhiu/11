import SwiftUI

/// 闸门计算器：环境档 × 阶段 → 仓位上限 + 试错开合标准 + 一页纸检查单
struct GateView: View {
    private let envs = ["上行", "震荡", "下行"]
    private let stages = ["启动发酵", "高潮", "分歧", "退潮"]

    /// 仓位上限矩阵 [环境][阶段]（%），与开仓交易体系手册 V3 同源
    private let matrix: [[Int]] = [
        [60, 50, 40, 15],
        [50, 40, 30, 10],
        [40, 30, 25, 10],
    ]

    @State private var envSel = 1    // 默认震荡
    @State private var stageSel = 0  // 默认启动发酵
    @EnvironmentObject var vm: PanelViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                pickerCard
                resultCard
                trialCard
                checklistCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(hex: 0x14181F).ignoresSafeArea())
    }

    // MARK: 卡片

    private var pickerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("环境档 × 阶段").font(.callout)
            Picker("环境档", selection: $envSel) {
                ForEach(Array(envs.enumerated()), id: \.offset) { i, t in Text(t).tag(i) }
            }
            .pickerStyle(.segmented)
            Picker("阶段", selection: $stageSel) {
                ForEach(Array(stages.enumerated()), id: \.offset) { i, t in Text(t).tag(i) }
            }
            .pickerStyle(.segmented)
        }
        .cardStyle()
    }

    private var resultCard: some View {
        VStack(spacing: 8) {
            Text("仓位上限")
                .font(.caption).foregroundColor(.dim)
            Text("\(matrix[envSel][stageSel])%")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundColor(limitColor(matrix[envSel][stageSel]))
            Text("\(envs[envSel])市 · \(stages[stageSel])")
                .font(.callout).foregroundColor(.dim)
            // 结合盘面实时温度的提示
            if vm.snap.temp > 0 {
                Divider().background(Color(hex: 0x2A3140))
                Text("当前情绪温度 \(String(format: "%.1f", vm.snap.temp))° · 炸板率 \(String(format: "%.0f", vm.snap.zbRate))%")
                    .font(.caption).foregroundColor(.dim)
                Text(gateHint)
                    .font(.callout)
                    .foregroundColor(gateHintColor)
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    /// 试错窗口开合标准（V3 补丁：修复期/退潮期首板试错的量化线）
    /// 注：「开」还需人工确认两项——跌停≤5家为连续出现、新方向板块厚度≥5只涨停（app 无法自动判定）
    private var trialCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("试错窗口标准").font(.callout)
            trialRow("开", "晋级率≥15% 且 跌停≤5家*", openCondition)
            trialRow("减半", "晋级率<10% 或 炸板率>40% 或 修复第3日", halfCondition)
            trialRow("关", "跌停>15家 或 晋级率0%（隔夜溢价归零）", closeCondition)
            Text("* 「开」另需人工确认：跌停≤5家为连续出现 + 新方向板块厚度≥5只涨停；「关」另含空间龙停牌/核按钮（需人工）")
                .font(.caption2).foregroundColor(.dim)
        }
        .cardStyle()
    }

    private var checklistCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("开仓前一页纸").font(.callout)
            Text("1. 环境档位确认：指数趋势 + 成交额 + 中军位置三者同向")
            Text("2. 情绪位置：温度不过热（<85°），非高潮次日")
            Text("3. 标的身份：空间龙/中位龙/换手龙，只做最强一支")
            Text("4. 封单强度：竞价封单/前日封单 缩水<30% 为高度分歧预警，>70% 为塌方")
            Text("5. 监管锚：最高板 ≥5板 时新仓接力降档处理")
            Text("6. 止损预设：买入同时写下 -5% 或破分时均线离场线")
        }
        .font(.callout)
        .foregroundColor(.dim)
        .cardStyle()
    }

    // MARK: 小部件

    private func trialRow(_ label: String, _ cond: String, _ ok: Bool) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                .background(ok ? Color.green.opacity(0.3) : Color(hex: 0x2A3140))
                .foregroundColor(ok ? .green : .dim)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            Text(cond).font(.callout).foregroundColor(ok ? .primary : .dim)
        }
    }

    private var openCondition: Bool {
        guard let p = vm.snap.promotion else { return false }
        return p >= 15 && vm.snap.dt <= 5
    }

    private var halfCondition: Bool {
        guard let p = vm.snap.promotion else { return false }
        return p < 10 || vm.snap.zbRate > 40
    }

    private var closeCondition: Bool {
        guard let p = vm.snap.promotion else { return false }
        return vm.snap.dt > 15 || p == 0
    }

    private var gateHint: String {
        if closeCondition { return "⚠️ 当前盘面触发【关】，空仓等待" }
        if halfCondition { return "⚠️ 当前盘面触发【减半】，仓位打五折" }
        if openCondition { return "✅ 量化线满足【开】（还需人工确认板块厚度）" }
        return "盘面信号不足，结合阶段位置判断"
    }

    private var gateHintColor: Color {
        if closeCondition { return .red }
        if halfCondition { return .orange }
        return .green
    }

    private func limitColor(_ v: Int) -> Color {
        v >= 50 ? .up : (v >= 30 ? .orange : .down)
    }
}
