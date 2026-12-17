import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: LotteryStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    lotteryPicker
                    latestCard

                    if let error = store.error {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote).foregroundStyle(.orange)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    }

                    if store.loading {
                        ProgressView("正在更新历史开奖数据…")
                            .frame(maxWidth: .infinity).padding()
                    }

                    statisticsSection

                    if store.kind.isDigitGame {
                        positionSection
                        if store.kind.isThreeDigitGame { dragSection }
                    }

                    recommendationSection
                    recentSection

                    Text("免责声明：本应用只对公开历史开奖数据进行统计与组合展示。彩票开奖结果具有随机性，冷热号、遗漏和历史频率均不能预测或保证未来中奖，请理性参与。")
                        .font(.caption2).foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
                .padding()
            }
            .background(Color(red: 0.035, green: 0.045, blue: 0.075))
            .navigationTitle("全能彩票分析")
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
        .preferredColorScheme(.dark)
    }

    private var lotteryPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("选择彩种").font(.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(LotteryKind.allCases) { kind in
                    Button {
                        guard store.kind != kind else { return }
                        store.kind = kind
                        Task { await store.load() }
                    } label: {
                        Text(kind.rawValue)
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(store.kind == kind ? Color.indigo : Color.white.opacity(0.07),
                                        in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .stroke(store.kind == kind ? Color.indigo.opacity(0.9) : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var latestCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(store.kind.rawValue + " · 开奖概览")
                    .font(.headline)
                Spacer()
                Label("公开数据", systemImage: "checkmark.seal")
                    .font(.caption2).foregroundStyle(.white.opacity(0.7))
            }
            if let latest = store.latest {
                Text("第 \(latest.issue) 期")
                    .font(.title2.bold())
                Text(latest.number)
                    .font(.title3.bold().monospacedDigit())
                    .tracking(1)
                    .foregroundStyle(.white)
                Text("\(latest.date)  ·  分析样本：近 \(store.recent100.count) 期")
                    .font(.caption).foregroundStyle(.white.opacity(0.72))
            } else {
                Text("等待加载开奖数据").foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(LinearGradient(colors: [.indigo.opacity(0.85), .purple.opacity(0.30)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 18))
    }

    private var statisticsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("号码频率统计", detail: "按最近100期加权统计各分区出现频率")
            ForEach(store.kind.zoneNames.indices, id: \.self) { index in
                if index < store.zoneRankings.count {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(store.kind.zoneNames[index]).font(.subheadline.weight(.semibold))
                        numberChips(Array(store.zoneRankings[index].prefix(12)),
                                    range: store.kind.zoneRanges[index])
                    }
                }
            }
        }
        .padding(14)
        .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
    }

    private var positionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("直选定位参考", detail: store.kind == .plw ? "万位、千位、百位、十位、个位分别列出5个高频数字" : "百位、十位、个位分别列出5个高频数字")
            ForEach(store.positionPicks) { pick in
                HStack {
                    Text(pick.position).font(.subheadline.weight(.semibold)).frame(width: 55, alignment: .leading)
                    Spacer()
                    ForEach(pick.digits, id: \.self) { digit in
                        Text("\(digit)")
                            .font(.headline.monospacedDigit())
                            .frame(width: 34, height: 34)
                            .background(.blue.opacity(0.24), in: Circle())
                    }
                }
                .padding(9)
                .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
            }
            if store.kind.isThreeDigitGame {
                Picker("组选玩法", selection: $store.playMode) {
                    ForEach(PlayMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                }
                .pickerStyle(.segmented)
                .onChange(of: store.playMode) { _ in store.recalculate() }
            }
        }
    }

    private var dragSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("胆码拖码", detail: "福彩3D、排列三支持四种组合设置")
            Picker("胆码拖码模式", selection: $store.dragMode) {
                ForEach(DragMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
            }
            .pickerStyle(.segmented)
            .onChange(of: store.dragMode) { _ in store.recalculate() }
            HStack(alignment: .top, spacing: 18) {
                digitGroup("胆码", values: store.bankerDigits, tint: .orange)
                digitGroup("拖码", values: store.dragDigits, tint: .teal)
            }
        }
        .padding(14)
        .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
    }

    private func digitGroup(_ title: String, values: [Int], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 7) {
                ForEach(values, id: \.self) { value in
                    Text("\(value)")
                        .font(.headline)
                        .frame(width: 32, height: 32)
                        .background(tint.opacity(0.23), in: Circle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var recommendationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("10组号码参考", detail: "根据各分区历史频率生成，不代表中奖概率")
            if store.candidates.isEmpty {
                Text("暂无推荐数据，请先更新开奖历史。").foregroundStyle(.secondary)
            } else {
                ForEach(Array(store.candidates.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 10) {
                        Text(String(format: "%02d", index + 1))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 25)
                        Text(item.number)
                            .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        Text(String(format: "%.0f", item.score))
                            .font(.caption.bold()).foregroundStyle(.orange)
                    }
                    .padding(.vertical, 9)
                    .padding(.horizontal, 10)
                    .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            heading("最近开奖", detail: "数据来源：公开历史开奖数据集")
            ForEach(store.draws.prefix(10)) { draw in
                HStack(spacing: 8) {
                    Text("第\(draw.issue)期")
                        .font(.caption)
                        .frame(width: 88, alignment: .leading)
                    Spacer()
                    Text(draw.number)
                        .font(.subheadline.bold().monospacedDigit())
                        .lineLimit(1)
                    Text(draw.date)
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(.vertical, 7)
                .overlay(alignment: .bottom) { Divider().opacity(0.22) }
            }
        }
    }

    private func numberChips(_ values: [Int], range: ClosedRange<Int>) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 31), spacing: 6)], spacing: 7) {
            ForEach(values, id: \.self) { value in
                Text(range.upperBound > 9 ? String(format: "%02d", value) : String(value))
                    .font(.caption.bold().monospacedDigit())
                    .frame(width: 31, height: 31)
                    .background(.cyan.opacity(0.17), in: Circle())
            }
        }
    }

    private func heading(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.top, 3)
    }
}
