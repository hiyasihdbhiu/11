import Foundation

extension Array {
    /// 分片（腾讯行情接口单次最多约50只）
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}

// MARK: - 模型（与 v2-trading-terminal/engine.py 同源）

struct PanelSnapshot {
    var date = ""
    var time = ""
    var zt = 0
    var dt = 0
    var zb = 0
    var seal: Double? = nil          // 封板率 %
    var zbRate: Double = 0           // 炸板率 %
    var temp: Double = 0             // 情绪温度
    var promotion: Double? = nil     // 晋级率 %
    var amountYi: Double? = nil      // 两市成交额（亿）
    var avgPremium: Double? = nil    // 昨涨停今日平均溢价 %
    var zbFixRate: Double? = nil     // 昨炸板今日修复率 %（涨幅≥5%占比）
    var c20Count = 0                 // 20cm 涨停家数（30/68 开头）
    var yizhiCount = 0               // 一字板家数（竞价封死未开）
    var maxLbc = 0                   // 当前最高板（监管锚）
    var prevDate = ""                // 对照日（昨涨停/炸板池日期）
    var ladderDist: [Int: Int] = [:]
    var top: [LadderTop] = []
    var inds: [(String, Int)] = []
    var indexes: [IndexQuote] = []
    var watch: [WatchRow] = []
    var alerts: [Alert] = []
}

struct LadderTop: Identifiable {
    let id = UUID()
    let name: String
    let code: String
    let lbc: Int
    let fund: Double   // 封单 亿
}

struct IndexQuote: Identifiable {
    let id = UUID()
    let name: String
    let price: String
    let chg: Double
}

struct WatchRow: Identifiable {
    let id = UUID()
    let name: String
    let role: String
    let chg: Double
    let sealed: Bool
    let zbc: Int
    let fund: Double
}

struct Alert: Identifiable {
    let id = UUID()
    let level: String   // "紧急" / "警告"
    let msg: String
}

// MARK: - 风向标（对照 config.json，改这里）
// symbol 用腾讯格式：沪 shXXXXXX / 深 szXXXXXX
let WATCHLIST: [(symbol: String, name: String, role: String, wasYizhi: Bool)] = [
    ("sh600715", "文投控股", "AI应用空间龙", false),
    ("sh605255", "天普股份", "国产算力空间龙", true),
    ("sh603366", "日出东方", "玄学风向标", false),
    ("sz002578", "闽发铝业", "前总龙头", false),
]

let INDEX_SYMBOLS = ["sh000001", "sz399006", "sh000688"]

// MARK: - 东财/腾讯数据接口

private struct EMResponse: Decodable {
    let data: EMData?
}
private struct EMData: Decodable {
    let pool: [PoolStock]?
}
struct PoolStock: Decodable {
    let c: String?     // 代码
    let n: String?     // 名称
    let lbc: Int?      // 连板数
    let fund: Double?  // 封单资金(元)
    let zbc: Int?      // 炸板次数
    let hybk: String?  // 东财行业
    let zdf: Double?   // 涨跌幅(qs池)
    let fbt: String?   // 首次封板时间 HMMSS（一字板判定用）

    enum CodingKeys: String, CodingKey {
        case c, n, lbc, fund, zbc, hybk, zdf, fbt
    }

    /// 东财字段类型不稳定（fbt 有时是数字 92500 有时是字符串），逐个容错解码，
    /// 单个字段坏了不影响整条
    init(from decoder: Decoder) throws {
        let cc = try decoder.container(keyedBy: CodingKeys.self)
        c    = try? cc.decode(String.self, forKey: .c)
        n    = try? cc.decode(String.self, forKey: .n)
        lbc  = try? cc.decode(Int.self, forKey: .lbc)
        fund = try? cc.decode(Double.self, forKey: .fund)
        zbc  = try? cc.decode(Int.self, forKey: .zbc)
        hybk = try? cc.decode(String.self, forKey: .hybk)
        zdf  = try? cc.decode(Double.self, forKey: .zdf)
        if let s = try? cc.decode(String.self, forKey: .fbt) {
            fbt = s
        } else if let i = try? cc.decode(Int.self, forKey: .fbt) {
            fbt = String(i)
        } else {
            fbt = nil
        }
    }
}

final class EastmoneyFeed {
    private static let ut = "7eea3edcaed734bea9cbfc24409ed989"
    private let session = URLSession.shared

    static func today() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd"
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return f.string(from: Date())
    }

    /// 前一交易日：逐日回退跳过周末，最多回退3天（覆盖小长假）
    static func prevTradingDay(_ date: String) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        var d = fmt.date(from: date) ?? Date()
        for _ in 0..<3 {
            d = Calendar.current.date(byAdding: .day, value: -1, to: d) ?? d
            let wd = Calendar.current.component(.weekday, from: d)
            if wd != 1 && wd != 7 { break }
        }
        return fmt.string(from: d)
    }

    /// 6→沪(sh) 0/3→深(sz) 其余(北交所等)不支持
    static func tencentSymbol(_ code: String) -> String? {
        if code.hasPrefix("6") { return "sh\(code)" }
        if code.hasPrefix("0") || code.hasPrefix("3") { return "sz\(code)" }
        return nil
    }

    private func poolURL(_ topic: String, date: String, sort: String, pagesize: Int) -> URL {
        let s = "http://push2ex.eastmoney.com/\(topic)?ut=\(Self.ut)&dpt=wz.ztzt&Pageindex=0&pagesize=\(pagesize)&sort=\(sort)&date=\(date)"
        return URL(string: s)!
    }

    /// 拉取今日涨停/跌停/炸板/昨涨停今日表现，加昨涨停/昨炸板池（算平均溢价、修复率用）
    /// 昨池日期自动回退（周末/假日），最多再回退2天
    func pools(date: String) async throws -> (zt: [PoolStock], dtN: Int, zbN: Int, qs: [PoolStock],
                                              prevZt: [PoolStock], prevZb: [PoolStock], prevDate: String) {
        async let ztD = session.data(from: poolURL("getTopicZTPool", date: date, sort: "fbt%3Aasc", pagesize: 500))
        async let dtD = session.data(from: poolURL("getTopicDTPool", date: date, sort: "fund%3Aasc", pagesize: 200))
        async let zbD = session.data(from: poolURL("getTopicZBPool", date: date, sort: "fbt%3Aasc", pagesize: 200))
        async let qsD = session.data(from: poolURL("getTopicQSPool", date: date, sort: "zdf%3Aasc", pagesize: 200))
        let (z0, d0, b0, q0) = try await (ztD, dtD, zbD, qsD)
        func decodeOpt(_ t: (Data, URLResponse)?) -> [PoolStock] {
            guard let t = t else { return [] }
            return (try? JSONDecoder().decode(EMResponse.self, from: t.0).data?.pool) ?? []
        }
        // 昨池：prevTradingDay 起，若为空继续回退
        var prevDate = Self.prevTradingDay(date)
        var prevZt: [PoolStock] = []
        var prevZb: [PoolStock] = []
        for i in 0..<3 {
            if i > 0 { prevDate = Self.prevTradingDay(prevDate) }
            let ztP = try? await session.data(from: poolURL("getTopicZTPool", date: prevDate, sort: "fbt%3Aasc", pagesize: 500))
            let list = decodeOpt(ztP)
            if !list.isEmpty { prevZt = list; break }
        }
        let zbP = try? await session.data(from: poolURL("getTopicZBPool", date: prevDate, sort: "fbt%3Aasc", pagesize: 200))
        prevZb = decodeOpt(zbP)
        return (decodeOpt(z0), decodeOpt(d0).count, decodeOpt(b0).count, decodeOpt(q0),
                prevZt, prevZb, prevDate)
    }

    /// 腾讯批量行情（GBK），返回 [symbol: (name, price, chg, amountWan)]
    /// 注意：单次超约50只行情会静默返回空，必须分片
    func quotes(symbols: [String]) async -> [String: (name: String, price: String, chg: Double, amountWan: Double)] {
        var out: [String: (String, String, Double, Double)] = [:]
        for chunk in symbols.chunked(into: 50) {
            out.merge(await quotesChunk(chunk)) { _, new in new }
        }
        return out
    }

    private func quotesChunk(_ symbols: [String]) async -> [String: (name: String, price: String, chg: Double, amountWan: Double)] {
        guard !symbols.isEmpty,
              let url = URL(string: "https://qt.gtimg.cn/q=\(symbols.joined(separator: ","))"),
              let (data, _) = try? await session.data(from: url)
        else { return [:] }
        let enc = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        guard let text = String(data: data, encoding: String.Encoding(rawValue: enc))
        else { return [:] }
        var out: [String: (String, String, Double, Double)] = [:]
        for line in text.split(separator: ";") {
            guard let eq = line.firstIndex(of: "="),
                  line.last == "\"", line.count > 3 else { continue }
            let sym = String(line[line.index(line.startIndex, offsetBy: 2)..<eq])
            let body = line[line.index(after: eq)...].dropFirst().dropLast()
            let f = body.split(separator: "~").map(String.init)
            guard f.count > 37 else { continue }
            if let chg = Double(f[32]) {
                out[sym] = (f[1], f[3], chg, Double(f[37]) ?? 0)
            }
        }
        return out
    }
}

// MARK: - V2 规则引擎（与 engine.py 同源）

enum V2Engine {
    /// 锚点：涨停60/跌停10/炸板率35% ≈ 50°
    static func temperature(zt: Int, dt: Int, zb: Int) -> Double {
        let zbRate = Double(zb) / Double(max(1, zt + zb))
        let t = 50 + Double(zt - 60) * 0.4 - Double(dt - 10) * 1.2 - (zbRate - 0.35) * 100
        return max(5, min(98, (t * 10).rounded() / 10))
    }

    /// 晋级率：昨涨停中今日继续涨停(涨幅≥9.5%)的比例；空池返回 nil
    static func promotion(qs: [PoolStock]) -> Double? {
        let vals = qs.compactMap { $0.zdf }   // 字段缺失时返回 nil，不显示假数据
        guard !vals.isEmpty else { return nil }
        let up = vals.filter { $0 >= 9.5 }.count
        return (Double(up) / Double(vals.count) * 1000).rounded() / 10
    }

    /// 警报规则（只报 紧急/警告 级）
    static func alerts(zt: Int, dt: Int, seal: Double?, temp: Double,
                       prevTemp: Double?, watch: [WatchRow]) -> [Alert] {
        var a: [Alert] = []
        if dt >= 20 {
            a.append(.init(level: "紧急", msg: "跌停 \(dt) 家，恐慌未收敛，冰点参考线≤10"))
        }
        if zt >= 15 && dt >= 15 && abs(zt - dt) <= 5 {
            a.append(.init(level: "紧急", msg: "涨停(\(zt))≈跌停(\(dt))：踩踏结构，按V2条款降仓"))
        }
        if let s = seal, s <= 55, zt >= 40 {
            a.append(.init(level: "警告", msg: "封板率仅\(s)%，炸板风险偏高"))
        }
        for w in watch where w.chg <= -7 {
            a.append(.init(level: "紧急", msg: "\(w.name)跌\(w.chg)%，A杀预警，全线降仓"))
        }
        if let p = prevTemp, p >= 85, temp <= 60 {
            a.append(.init(level: "警告", msg: "温度骤降 \(p)°→\(temp)°，警惕情绪末段"))
        }
        return a
    }
}
