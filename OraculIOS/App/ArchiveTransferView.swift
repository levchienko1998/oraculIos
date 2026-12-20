import SwiftUI
import UniformTypeIdentifiers

private extension AppLanguage {
    var archiveTransferTitle: String {
        text(russian: "Архив с собой", english: "Take your archive", ukrainian: "Архів із собою")
    }
}

struct ArchiveTransferLink: View {
    let viewModel: OracleViewModel
    let language: AppLanguage

    var body: some View {
        NavigationLink {
            ArchiveTransferView(viewModel: viewModel, language: language)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.title2)
                    .foregroundStyle(OracleTheme.yellow)
                Text(language.archiveTransferTitle)
                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(OracleTheme.muted)
            }
            .padding(14)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel))
        .accessibilityIdentifier("archive-transfer")
    }
}

private struct ArchiveFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              data.count <= ArchiveTransfer.byteLimit else { throw ArchiveTransfer.Failure.invalid }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }

    static func read(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var data = Data()
        while let chunk = try file.read(upToCount: 64 * 1024), !chunk.isEmpty {
            guard data.count + chunk.count <= ArchiveTransfer.byteLimit else { throw ArchiveTransfer.Failure.tooLarge }
            data.append(chunk)
        }
        return data
    }
}

private struct ArchiveTransferView: View {
    @ObservedObject var viewModel: OracleViewModel
    let language: AppLanguage
    @State private var preview: ArchiveTransfer?
    @State private var document: ArchiveFile?
    @State private var exporting = false
    @State private var importing = false
    @State private var working = false
    @State private var status: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if working {
                    ProgressView().frame(maxWidth: .infinity)
                } else if let preview {
                    review(preview)
                } else {
                    choices
                }
            }
            .font(.system(.subheadline, design: .monospaced))
            .foregroundStyle(.white)
            .frame(maxWidth: 520)
            .padding(18)
            .frame(maxWidth: .infinity)
        }
        .background(OracleTheme.background.ignoresSafeArea())
        .navigationTitle(language.archiveTransferTitle)
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: "FiscalOracle-" + ReceiptDates.dayKey(Date())) { result in
            document = nil
            switch result {
            case .success:
                status = language.text(russian: "Архив сохранён.", english: "Archive saved.", ukrainian: "Архів збережено.")
            case .failure(let error):
                report(error, exporting: true)
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do { inspect(try result.get()) } catch { report(error) }
        }
        .alert(language.archiveTransferTitle, isPresented: Binding(
            get: { status != nil }, set: { if !$0 { status = nil } }
        )) {
            Button("OK") { status = nil }
        } message: { Text(status ?? "") }
    }

    @ViewBuilder private var choices: some View {
        Label(language.text(russian: "Перенос между iOS и Android", english: "Move between iOS and Android",
                            ukrainian: "Перенесення між iOS та Android"), systemImage: "doc.on.doc")
            .font(.system(.headline, design: .monospaced))
        Text(language.text(
            russian: "В файле будут все чеки с текстом и датами, избранное, отмены, отметки, находки и значок. Настройки и напоминания останутся на телефоне.",
            english: "The file contains all receipt texts and dates, favorites, cancellations, marks, discoveries and your badge. Settings and reminders stay on this phone.",
            ukrainian: "У файлі будуть усі тексти й дати чеків, обране, скасування, відмітки, знахідки та значок. Налаштування й нагадування залишаться на телефоні."
        ))
        Label(language.text(
            russian: "Файл не зашифрован. Любой, у кого он есть, сможет прочитать чеки. Передавайте его только тем, кому доверяете.",
            english: "This file isn’t encrypted. Anyone with a copy can read your receipts. Share it only with people you trust.",
            ukrainian: "Файл не зашифровано. Кожен, хто має копію, зможе прочитати чеки. Передавайте його лише тим, кому довіряєте."
        ), systemImage: "lock.open")
        .foregroundStyle(OracleTheme.yellow)
        key(language.text(russian: "Сохранить в файл", english: "Save to file", ukrainian: "Зберегти у файл"),
            icon: "square.and.arrow.up", action: export)
        Divider().overlay(OracleTheme.muted)
        Text(language.text(
            russian: "Откройте файл JSON из приложения. Сначала вы увидите результат проверки. Без подтверждения архив не изменится.",
            english: "Open a JSON file saved by the app. Review the results before confirming any changes.",
            ukrainian: "Відкрийте файл JSON із застосунку. Спершу ви побачите результат перевірки. Без підтвердження архів не зміниться."
        ))
        key(language.text(russian: "Открыть файл", english: "Open file", ukrainian: "Відкрити файл"),
            icon: "folder", action: { importing = true })
    }

    @ViewBuilder private func review(_ plan: ArchiveTransfer) -> some View {
        Text(language.text(russian: "Проверка файла", english: "File review", ukrainian: "Перевірка файлу"))
            .font(.system(.title2, design: .monospaced, weight: .bold))
        VStack(spacing: 12) {
            LabeledContent(language.text(russian: "Новые", english: "New", ukrainian: "Нові"), value: "\(plan.added)")
            LabeledContent(language.text(russian: "Дубликаты", english: "Duplicates", ukrainian: "Дублікати"),
                           value: "\(plan.duplicates)")
            LabeledContent(language.text(russian: "Конфликты", english: "Conflicts", ukrainian: "Конфлікти"),
                           value: "\(plan.conflicts)")
        }
        .padding(20)
        .foregroundStyle(OracleTheme.ink, OracleTheme.ink)
        .background(ReceiptPaperShape().fill(OracleTheme.paper))
        if plan.added == 0 && !plan.collectionChanges {
            Text(language.text(
                russian: "Добавлять нечего. Чеки и коллекция на этом телефоне останутся без изменений.",
                english: "Nothing to add. Receipts and discoveries on this phone will stay as they are.",
                ukrainian: "Немає чого додати. Чеки й колекція на цьому телефоні залишаться без змін."
            ))
        } else {
            Text(language.text(
                russian: "Добавятся только новые чеки. При конфликте останется местная версия. Чек дня не изменится.",
                english: "Only new receipts will be added. Local copies win conflicts. Today’s receipt won’t change.",
                ukrainian: "Додадуться лише нові чеки. У разі конфлікту залишиться місцева версія. Чек дня не зміниться."
            ))
        }
        if plan.collectionChanges {
            Text(language.text(
                russian: "Коллекция аномалий дополнится без повторного начисления находок.",
                english: "Your anomaly collection will also update, without counting discoveries twice.",
                ukrainian: "Колекція аномалій поповниться без повторного нарахування знахідок."
            ))
        }
        if plan.added > 0 || plan.collectionChanges {
            key(language.text(russian: "Объединить", english: "Merge", ukrainian: "Об’єднати"), icon: "tray.and.arrow.down") {
                do {
                    try viewModel.mergeArchive(plan)
                    status = language.text(russian: "Добавлено чеков: \(plan.added).",
                                           english: "Receipts added: \(plan.added).", ukrainian: "Додано чеків: \(plan.added).")
                } catch { report(error) }
                preview = nil
            }
        }
        Button { preview = nil } label: {
            Text(language.text(russian: "Закрыть", english: "Close", ukrainian: "Закрити"))
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel))
    }

    private func key(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(.headline, design: .monospaced))
                .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.yellow, foreground: OracleTheme.ink))
    }

    private func export() {
        working = true
        let profile = viewModel.profile
        Task {
            defer { working = false }
            do {
                let data = try await Task.detached { try ArchiveTransfer.export(profile) }.value
                document = ArchiveFile(data: data)
                exporting = true
            } catch { report(error, exporting: true) }
        }
    }

    private func inspect(_ url: URL) {
        working = true
        let profile = viewModel.profile
        Task {
            defer { working = false }
            do {
                preview = try await Task.detached {
                    try ArchiveTransfer(data: ArchiveFile.read(url), into: profile)
                }.value
            } catch { report(error) }
        }
    }

    private func report(_ error: Error, exporting: Bool = false) {
        switch error {
        case let error as CocoaError where error.code == .userCancelled:
            return
        case ArchiveTransfer.Failure.tooLarge:
            status = language.text(russian: "Лимит: 10 МБ и 10 000 чеков.", english: "Limit: 10 MB and 10,000 receipts.",
                                   ukrainian: "Ліміт: 10 МБ і 10 000 чеків.")
        case ArchiveTransfer.Failure.stale:
            status = language.text(russian: "Архив изменился. Откройте файл ещё раз.",
                                   english: "The archive changed. Please reopen the file.",
                                   ukrainian: "Архів змінився. Відкрийте файл ще раз.")
        default:
            status = exporting ? language.text(
                russian: "Не удалось сохранить файл.", english: "Couldn’t save the file.",
                ukrainian: "Не вдалося зберегти файл."
            ) : language.text(
                russian: "Файл недоступен, повреждён или не поддерживается. Архив не изменился.",
                english: "The file is unavailable, damaged or unsupported. The archive is unchanged.",
                ukrainian: "Файл недоступний, пошкоджений або не підтримується. Архів не змінився."
            )
        }
    }
}
