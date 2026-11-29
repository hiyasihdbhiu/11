import SwiftUI

/// V3 手册速查页：闸门表 / 阶段识别 / 试错开合 / 失败剧本速查
struct ManualView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                section("仓位闸门表（第零层）") {
                    grid([
                        ["环境＼阶段", "启动/发酵", "高潮", "分歧", "退潮"],
                        ["上行通道", "≤60%", "≤50%", "≤40%", "≤15%"],
                        ["震荡市", "≤50%", "≤40%", "≤30%", "≤10%"],
                        ["下行通道", "≤40%", "≤30%", "≤25%", "≤5-10%"],
                    ])
                    note("单日大阳不改档；上行需「大阳站上关键位＋次日守住一半＋中军抗跌」三项确认")
                }
                section("阶段识别") {
                    rows([
                        ("启动期", "新题材首板≥5只同题材，尚无高度 → 先锋试错10-15%"),
                        ("发酵期", "2-3板助攻+空间龙确立+中军放量 → 主战场 20-30%"),
                        ("高潮期", "空间龙≥5板或连续一字、温度≥85° → 持筹不加仓"),
                        ("分歧期", "空间龙首次放量开板/断板、涨停腰斩 → 只看回流信号"),
                        ("退潮期", "断板无回流/A杀 → 空仓，或新题材试错≤10%"),
                    ])
                }
                section("试错窗口开合（修复期）") {
                    rows([
                        ("开", "跌停≤5家 + 晋级率≥15% + 新方向≥5只涨停"),
                        ("减半", "修复第3日 / 晋级率<10% / 炸板率>40%"),
                        ("关", "跌停>15家 / 空间龙停牌·核按钮 / 隔夜溢价归零"),
                    ])
                    note("窗口开着也只买首板/2板分歧转一致，单票≤2%总仓")
                }
                section("失败剧本速查") {
                    rows([
                        ("一字陷阱", "连续一字无换手空间龙 → 不排一字，开板只看不做"),
                        ("烂板回封", "炸板>5次或回封封单<0.5亿 → 当日删除"),
                        ("封单塌方", "竞价封单较前日缩水>70% → 只观察不博弈"),
                        ("中位接力", "一字梯队成员次日无溢价 → 2板以上非龙全删"),
                        ("反包次日", "妖股反包/前空间板反包 → 第二天永远不接"),
                        ("天花板赌博", "4赌5、5赌6 = 赌监管 → 天花板被顶破当日只观察"),
                        ("空间龙停牌", "盘中停牌核查 → 高度真空，直接退潮仓位"),
                    ])
                }
                section("红线") {
                    rows([
                        ("机械止损", "单票 -7% 无条件执行；连亏两笔当日停开仓"),
                        ("清单外不做", "复盘没写进清单的票一律不买"),
                        ("降级不隔夜", "降级链条触发当日执行"),
                        ("周五降档", "周五统一降一档；外盘剧震次日再降一档"),
                    ])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(hex: 0x14181F).ignoresSafeArea())
        .navigationTitle("手册 V3 速查")
    }

    // MARK: 小部件

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
        }
        .padding(14)
        .background(Color(hex: 0x1D2330))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func rows(_ items: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top) {
                    Text(item.0)
                        .font(.caption).bold()
                        .foregroundColor(.orange)
                        .frame(width: 76, alignment: .leading)
                    Text(item.1).font(.callout)
                }
            }
        }
    }

    private func grid(_ rows: [[String]]) -> some View {
        VStack(spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                HStack(spacing: 4) {
                    ForEach(Array(row.enumerated()), id: \.offset) { c, cell in
                        Text(cell)
                            .font(.caption2)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(r == 0 || c == 0 ? Color(hex: 0x2A3140) : Color.clear)
                            .foregroundColor(r == 0 ? .white : (c == 0 ? .dim : .primary))
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.caption2).foregroundColor(.dim)
    }
}
