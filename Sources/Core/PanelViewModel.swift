import Foundation
import UserNotifications

/// 面板状态 + 20秒轮询 + 本地紧急通知
@MainActor
final class PanelViewModel: NSObject, ObservableObject {

    @Published var snap = PanelSnapshot()
    @Published var lastError: String?

    private let feed = EastmoneyFeed()
    private var timer: Timer?
    private var prevTemp: Double?
    private var firedAlerts: Set<String> = []

    // MARK: 生命周期

    func start() {
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        Task { await refresh() }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { await self.refresh() }
        }
    }

    // MARK: 刷新

    func refresh() async {
        let date = EastmoneyFeed.today()
        do {
            let (ztP, dtN, zbN, qs, prevZt, prevZb, prevDate) = try await feed.pools(date: date)

            // 行情（腾讯，自动分片）：指数 + 深成指(成交额) + 风向标 + 昨涨停/昨炸板
            let prevZtSyms = prevZt.compactMap { $0.c.flatMap(EastmoneyFeed.tencentSymbol) }
            let prevZbSyms = prevZb.compactMap { $0.c.flatMap(EastmoneyFeed.tencentSymbol) }
            let syms = INDEX_SYMBOLS + ["sz399001"] + WATCHLIST.map { $0.symbol }
                       + prevZtSyms + prevZbSyms
            let q = await feed.quotes(symbols: syms)

            var s = PanelSnapshot()
            s.date = date
            s.time = Self.nowTime()
            s.prevDate = prevDate
            s.zt = ztP.count
            s.dt = dtN
            s.zb = zbN
            let total = s.zt + s.zb
            s.seal = total > 0 ? (Double(s.zt * 1000 / total) / 10) : nil
            s.zbRate = total > 0 ? (Double(s.zb * 1000 / total) / 10) : 0
            s.temp = V2Engine.temperature(zt: s.zt, dt: s.dt, zb: s.zb)

            // 两市成交额（上证+深证，万元→亿）
            let amtWan = (q["sh000001"]?.amountWan ?? 0) + (q["sz399001"]?.amountWan ?? 0)
            s.amountYi = amtWan > 0 ? (amtWan / 10000 * 10).rounded() / 10 : nil

            // 晋级率/平均溢价：昨涨停池 × 今日行情自算（东财QS池接口不稳，作降级）
            let prevChgs = prevZtSyms.compactMap { q[$0]?.chg }
            if !prevChgs.isEmpty {
                let up = prevChgs.filter { $0 >= 9.5 }.count
                s.promotion = (Double(up) / Double(prevChgs.count) * 1000).rounded() / 10
                let premSum = prevChgs.reduce(0.0, +)   
                s.avgPremium = ((premSum / Double(prevChgs.count) * 100).rounded()) / 100
            } else {
                s.promotion = V2Engine.promotion(qs: qs)
            }

            // 昨炸板修复率（涨幅≥5%占比）
            let zbChgs = prevZbSyms.compactMap { q[$0]?.chg }
            if !zbChgs.isEmpty {
                let fixed = zbChgs.filter { $0 >= 5 }.count
                s.zbFixRate = (Double(fixed) / Double(zbChgs.count) * 1000).rounded() / 10
            }

            // 结构：20cm / 一字 / 最高板
            s.c20Count = ztP.filter { $0.c?.hasPrefix("30") == true || $0.c?.hasPrefix("68") == true }.count
            // 注意：东财 fbt 是 HMMSS（无补零），9:25:59 前封死 = 竞价一字
            s.yizhiCount = ztP.filter {
                ($0.zbc ?? 0) == 0 && ($0.fbt ?? "999999") <= "92559"
            }.count
            s.maxLbc = ztP.compactMap { $0.lbc }.max() ?? 0

            // 梯队
            var dist: [Int: Int] = [:]
            var tops: [LadderTop] = []
            for st in ztP {
                let lbc = st.lbc ?? 0
                dist[lbc, default: 0] += 1
                if lbc >= 3, let n = st.n, let c = st.c {
                    tops.append(.init(name: n, code: c, lbc: lbc,
                                        fund: ((st.fund ?? 0) / 1e8 * 100).rounded() / 100))
                }
            }
            s.ladderDist = dist
            s.top = tops.sorted { $0.lbc > $1.lbc }.prefix(8).map { $0 }

            // 行业宽度
            var c = [String: Int]()
            for st in ztP { c[st.hybk ?? "未知", default: 0] += 1 }
            s.inds = c.sorted { $0.value > $1.value }.prefix(6).map { ($0.key, $0.value) }

            // 指数
            s.indexes = INDEX_SYMBOLS.compactMap { sym in
                guard let v = q[sym] else { return nil }
                return IndexQuote(name: v.name, price: v.price, chg: v.chg)
            }

            // 风向标（涨停池信息 + 实时涨跌合并）
            var ztMap: [String: (zbc: Int, fund: Double)] = [:]
            for st in ztP {
                if let sym = st.c.flatMap(EastmoneyFeed.tencentSymbol) {
                    ztMap[sym] = (st.zbc ?? 0, (st.fund ?? 0) / 1e8)
                }
            }
            s.watch = WATCHLIST.compactMap { w in
                guard let v = q[w.symbol] else { return nil }
                let sealed = v.chg >= 9.5
                let extra = ztMap[w.symbol] ?? (0, 0)
                return WatchRow(name: w.name, role: w.role, chg: v.chg, sealed: sealed,
                                 zbc: extra.zbc, fund: extra.fund)
            }

            // 警报（每条当天只报一次，紧急级弹本地通知）
            let alerts = V2Engine.alerts(zt: s.zt, dt: s.dt, seal: s.seal, temp: s.temp,
                                         prevTemp: prevTemp, watch: s.watch)
            for a in alerts where !firedAlerts.contains(a.msg) {
                firedAlerts.insert(a.msg)
                if a.level == "紧急" { notify(a.msg) }
            }
            s.alerts = alerts
            prevTemp = s.temp

            snap = s
            lastError = nil
        } catch {
            lastError = String(describing: error)
        }
    }

    // MARK: 通知

    private func notify(_ msg: String) {
        let content = UNMutableNotificationContent()
        content.title = "V2 紧急警报"
        content.body = msg
        content.sound = .default
        let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    private static func nowTime() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return f.string(from: Date())
    }
}

extension PanelViewModel: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                              willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .sound]   // 前台也弹横幅
    }
}
