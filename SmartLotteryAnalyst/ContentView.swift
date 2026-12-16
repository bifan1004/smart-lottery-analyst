import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: LotteryStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("彩种", selection: $store.kind) {
                        ForEach(LotteryKind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.kind) { _ in Task { await store.load() } }

                    summaryCard

                    if let error = store.error {
                        Text(error).font(.footnote).foregroundStyle(.orange)
                    }

                    if store.loading {
                        ProgressView("正在更新开奖数据…")
                            .frame(maxWidth: .infinity).padding()
                    }

                    positionSection
                    dragSection
                    candidateSection
                    recentSection

                    Text("免责声明：号码按历史频率和简单组合指标排序，仅供统计研究。彩票开奖结果具有随机性，历史数据不能保证未来结果或中奖。")
                        .font(.caption2).foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
                .padding()
            }
            .background(Color(red: 0.035, green: 0.045, blue: 0.075))
            .navigationTitle("智能彩票分析师")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await store.load() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(store.loading)
                }
            }
            .task { if store.draws.isEmpty { await store.load() } }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(store.kind.rawValue + " · 统计分析").font(.title2.bold())
            if let latest = store.latest {
                Text("最新第\(latest.issue)期  \(latest.number)")
                    .font(.headline)
                Text("\(latest.date)  |  分析样本：近\(store.recent100.count)期")
                    .font(.caption).foregroundStyle(.white.opacity(0.7))
            } else {
                Text("等待开奖数据").foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(LinearGradient(colors: [.indigo.opacity(0.7), .purple.opacity(0.25)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 18))
    }

    private var positionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("直选定位推荐", detail: "百位、十位、个位分别推荐5个数字")
            ForEach(store.positionPicks) { pick in
                HStack {
                    Text(pick.position).frame(width: 55, alignment: .leading).fontWeight(.semibold)
                    Spacer()
                    ForEach(pick.digits, id: \.self) { digit in
                        Text("\(digit)")
                            .font(.headline.monospacedDigit())
                            .frame(width: 34, height: 34)
                            .background(.blue.opacity(0.25), in: Circle())
                    }
                }
                .padding(10)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private var dragSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("胆码拖码", detail: "两个彩种均支持四种组合模式")
            Picker("胆码拖码模式", selection: $store.dragMode) {
                ForEach(DragMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: store.dragMode) { _ in store.recalculate() }
            HStack(alignment: .top, spacing: 16) {
                digitGroup("胆码", values: store.bankerDigits, color: .orange)
                digitGroup("拖码", values: store.dragDigits, color: .teal)
            }
        }
    }

    private func digitGroup(_ title: String, values: [Int], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(values, id: \.self) { value in
                    Text("\(value)")
                        .font(.headline)
                        .frame(width: 32, height: 32)
                        .background(color.opacity(0.23), in: Circle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var candidateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("玩法参考号码 TOP 100", detail: "按简单统计评分排序；直选有序，组三组六按形态筛选")
            Picker("玩法", selection: $store.playMode) {
                ForEach(PlayMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: store.playMode) { _ in store.recalculate() }

            if store.candidates.isEmpty {
                Text("暂无号码，请先更新历史数据。").foregroundStyle(.secondary)
            } else {
                ForEach(Array(store.candidates.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 12) {
                        Text(String(format: "%02d", index + 1))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 25)
                        Text(item.number)
                            .font(.title3.bold().monospacedDigit())
                            .tracking(3)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(String(format: "%.1f分", item.score))
                                .font(.subheadline.bold()).foregroundStyle(.orange)
                            Text(item.reason)
                                .font(.system(size: 9)).foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)
                    .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading("最近开奖", detail: "数据源：公开历史开奖数据")
            ForEach(store.draws.prefix(8)) { draw in
                HStack {
                    Text("第\(draw.issue)期")
                    Spacer()
                    Text(draw.number).font(.headline.monospacedDigit())
                    Text(draw.date).font(.caption2).foregroundStyle(.secondary)
                }
                .padding(.vertical, 7)
                .overlay(alignment: .bottom) { Divider().opacity(0.25) }
            }
        }
    }

    private func heading(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.top, 5)
    }
}
