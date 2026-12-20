import SwiftUI

struct WeeklyReportLink: View {
    let viewModel: OracleViewModel
    let language: AppLanguage

    var body: some View {
        NavigationLink {
            WeeklyReportView(viewModel: viewModel, language: language)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "chart.bar.fill")
                    .font(.title2)
                    .foregroundStyle(OracleTheme.teal)
                VStack(alignment: .leading, spacing: 4) {
                    Text(language.shiftCloseTitle)
                        .font(.system(.subheadline, design: .monospaced, weight: .bold))
                    Text(language.weeklyReportTitle)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(OracleTheme.muted)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(OracleTheme.muted)
            }
            .padding(14)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel))
        .accessibilityIdentifier("weekly-report")
    }
}

private struct WeeklyReportView: View {
    @ObservedObject var viewModel: OracleViewModel
    let language: AppLanguage
    @State private var weeksBack = 0
    @State private var outgoing: SharePayload?

    var body: some View {
        let now = Date()
        let selected = Calendar.current.date(byAdding: .weekOfYear, value: -weeksBack, to: now) ?? now
        let report = WeeklyReport(receipts: viewModel.profile.history, containing: selected, asOf: now)
        let preview = SharePayload(
            image: ReceiptImageRenderer.renderWeeklyReport(report, language: language),
            text: report.shareText(language: language)
        )
        ScrollView {
            VStack(spacing: 8) {
                weekSelector(report)
                Image(uiImage: preview.image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel(preview.text)
                Text(language.text(
                    russian: "На карточке только итоги недели, без текста чеков.",
                    english: "Only weekly totals are shared, never receipt text.",
                    ukrainian: "На картці лише підсумки тижня, без текстів чеків."
                ))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(OracleTheme.muted)
                .multilineTextAlignment(.center)
            }
            .frame(maxWidth: 520)
            .padding(14)
            .frame(maxWidth: .infinity)
        }
        .background(OracleTheme.background.ignoresSafeArea())
        .navigationTitle(language.shiftCloseTitle)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button {
                outgoing = preview
            } label: {
                Label(language.text(russian: "Поделиться", english: "Share", ukrainian: "Поділитися"),
                      systemImage: "square.and.arrow.up")
                    .font(.system(.headline, design: .monospaced))
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(TerminalKeyStyle(color: OracleTheme.yellow, foreground: OracleTheme.ink))
            .accessibilityIdentifier("share-weekly-report")
            .frame(maxWidth: 520)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(OracleTheme.background)
        }
        // Keep the text for VoiceOver, and send just the exact card shown in the preview.
        .sheet(item: $outgoing) { ShareSheet(items: [$0.image]) }
    }

    private func weekSelector(_ report: WeeklyReport) -> some View {
        HStack(spacing: 8) {
            Button {
                weeksBack += 1
            } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel(language.text(russian: "Предыдущая неделя", english: "Previous week", ukrainian: "Попередній тиждень"))
            Text(report.dateRange(language: language))
                .font(.system(.footnote, design: .monospaced, weight: .bold))
                .foregroundStyle(OracleTheme.paper)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Button {
                weeksBack -= 1
            } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .accessibilityLabel(language.text(russian: "Следующая неделя", english: "Next week", ukrainian: "Наступний тиждень"))
            .disabled(weeksBack == 0)
            .opacity(weeksBack == 0 ? 0.35 : 1)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel))
    }
}
