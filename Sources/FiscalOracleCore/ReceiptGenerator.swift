import Foundation

public protocol OracleRandomSource {
    mutating func nextInt(upperBound: Int) -> Int
}

public struct SystemOracleRandom: OracleRandomSource {
    private var generator = SystemRandomNumberGenerator()

    public init() {}

    public mutating func nextInt(upperBound: Int) -> Int {
        Int.random(in: 0..<max(1, upperBound), using: &generator)
    }
}

public struct SeededOracleRandom: OracleRandomSource {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    public mutating func nextInt(upperBound: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 32) % UInt64(max(1, upperBound)))
    }
}

public struct ReceiptGenerator {
    public let content: ReceiptContent
    public let language: AppLanguage

    private var declineReasons: [String] {
        if language == .ukrainian {
            return [
                "диван уже авторизовано",
                "внутрішній ліміт драматизму вичерпано",
                "операція потребує менше героїзму",
                "баланс тривоги тимчасово від'ємний",
                "система не знайшла підтвердження паніці",
                "користувач надто давно не їв",
                "термін дії сумнівів минув",
                "операція здається важливішою, ніж є насправді"
            ]
        }
        if language == .english {
            return [
                "the couch has already been authorized",
                "the internal drama limit has been reached",
                "this transaction requires less heroism",
                "the anxiety balance is temporarily negative",
                "the system found no evidence supporting panic",
                "the customer has not eaten recently",
                "the doubts have passed their expiration date",
                "the transaction looks more important than it is"
            ]
        }
        return [
            "диван уже авторизован",
            "внутренний лимит драматизма исчерпан",
            "операция требует меньше героизма",
            "баланс тревоги временно отрицательный",
            "система не нашла подтверждения панике",
            "пользователь слишком давно не ел",
            "срок действия сомнений истек",
            "операция выглядит важнее, чем является"
        ]
    }

    private var serviceActs: [String] {
        if language == .ukrainian {
            return [
                "рух уперед зафіксовано",
                "чесну спробу прийнято",
                "право на паузу надано",
                "здоровий глузд знайдено",
                "зайвий поспіх списано",
                "малу перемогу зараховано"
            ]
        }
        if language == .english {
            return [
                "forward movement recorded",
                "one decent attempt accepted",
                "right to pause confirmed",
                "common sense reserve found",
                "false urgency written off",
                "small victory accounted for"
            ]
        }
        return [
            "зафиксирован факт движения вперед",
            "принята одна нормальная попытка",
            "подтверждено право на паузу",
            "обнаружен запас здравого смысла",
            "списана лишняя срочность",
            "учтена маленькая победа"
        ]
    }

    private var classifiedLines: [String] {
        if language == .ukrainian {
            return [
                "[ДАНІ ПРИХОВАНО]",
                "Пункт із закритого плану",
                "Подія без допуску",
                "Дані про вдалий фінал",
                "Таємна випадковість",
                "[РЯДОК ВИЛУЧЕНО]"
            ]
        }
        if language == .english {
            return [
                "[DATA REDACTED]",
                "Item from a sealed plan",
                "Unauthorized event",
                "Details of a good outcome",
                "Undisclosed coincidence",
                "[LINE REMOVED]"
            ]
        }
        return [
            "[ДАННЫЕ СКРЫТЫ]",
            "Пункт из закрытого плана",
            "Событие без допуска",
            "Сведения о хорошем исходе",
            "Неразглашенная случайность",
            "[СТРОКА ИЗЪЯТА]"
        ]
    }

    public init(content: ReceiptContent, language: AppLanguage = .russian) {
        self.content = content
        self.language = language
    }

    private struct ReceiptPool {
        let shop: String
        let items: ToneBuckets
        let predictions: ToneBuckets
    }

    private func receiptPool(for settings: TerminalSettings, at date: Date) -> ReceiptPool? {
        let choice = settings.receiptTheme.resolved(at: date)
        let support = settings.supportModeEnabled
        guard support || choice != nil else { return nil }
        let theme = content.themes.first { candidate in
            guard candidate.key == choice?.rawValue else { return false }
            if support { return !candidate.items.positive.isEmpty && !candidate.predictions.positive.isEmpty }
            return !candidate.items.isEmpty && !candidate.predictions.isEmpty
        }

        let shop: String
        if theme != nil, let choice {
            shop = language.text(russian: "Тема: ", english: "Theme: ", ukrainian: "Тема: ") + choice.title(language: language)
        } else if support {
            shop = language.text(russian: "Касса добрых мелочей", english: "Little Kindnesses", ukrainian: "Каса добрих дрібниць")
        } else {
            return nil
        }
        let items = theme?.items ?? content.items
        let predictions = theme?.predictions ?? content.predictions
        guard support else { return ReceiptPool(shop: shop, items: items, predictions: predictions) }

        // Limit the entire pool, not just the weights: fallback after exhaustion
        // must not bring back negative or neutral items or forecasts.
        let fallback = ReceiptContent.fallback(for: language)
        return ReceiptPool(
            shop: shop,
            items: ToneBuckets(positive: items.positive.isEmpty ? fallback.items.positive : items.positive),
            predictions: ToneBuckets(positive: predictions.positive.isEmpty ? fallback.predictions.positive : predictions.positive)
        )
    }

    private var winterCatalog: NewYearContent {
        guard let catalog = content.newYear, catalog.items.count >= 4,
              Set(catalog.items).count == catalog.items.count, Set(catalog.wishes).count >= 2
        else { return .fallback(language) }
        return catalog
    }

    private func festiveItems(store: FateStore, at date: Date, number: Int) -> [String] {
        let count = NewYearSeason.itemCount(store: store, at: date, number: number)
        guard count > 0 else { return [] }
        let catalog = winterCatalog.items
        // Outside the New Year shop the low two bits already determine eligibility.
        let first = (store == .newYear ? number : number / 4) % catalog.count
        guard count == 2 else { return [catalog[first]] }
        let offset = 1 + (number / catalog.count) % (catalog.count - 1)
        return [catalog[first], catalog[(first + offset) % catalog.count]]
    }

    public func generateWishReceipt<R: OracleRandomSource>(
        profile: inout OracleProfile, now: Date = Date(), random: inout R
    ) -> ReceiptDocument {
        let catalog = winterCatalog
        let items = pickItems(count: 4, probeTheme: nil, pool: ToneBuckets(positive: catalog.items),
                              profile: &profile, random: &random)
        // Keep wishes independent of the forecast history, even when alternating receipt types.
        let window = Set(catalog.wishes).count - 1
        let history = (profile.recentWishes ?? []).prefix(window)
        let available = catalog.wishes.filter { !history.contains($0) }
        let wish = available[random.nextInt(upperBound: available.count)]
        profile.recentWishes = [wish] + history.prefix(window - 1)
        recordGenerated(daily: false, tone: nil, kind: .regular, now: now, profile: &profile)
        return FateStore.newYear.issue(ReceiptDocument(
            createdAt: now, kind: .regular, isDaily: false, shop: language.wishReceiptTitle,
            cashier: "", number: String(1_000 + random.nextInt(upperBound: 9_000)),
            dateText: ReceiptDates.receiptDate(now, language: language), items: items, notices: [],
            total: language.text(russian: "одно заветное желание", english: "one heartfelt wish", ukrainian: "одне заповітне бажання"),
            payment: language.text(russian: "искра надежды", english: "a spark of hope", ukrainian: "іскра надії"),
            prediction: wish,
            footer: language.text(russian: "Загадай желание и сохрани чек.", english: "Make a wish and keep the receipt.",
                                  ukrainian: "Загадай бажання та збережи чек."),
            language: language
        ))
    }

    public func generate<R: OracleRandomSource>(
        daily: Bool,
        profile: inout OracleProfile,
        now: Date = Date(),
        random: inout R
    ) -> ReceiptDocument {
        let support = profile.settings.supportModeEnabled
        let store = profile.settings.store(at: now)
        let pool = receiptPool(for: profile.settings, at: now)
        let probeTheme = pool == nil ? pickProbeTheme(profile: &profile, now: now, random: &random) : nil
        let kind: ReceiptKind = support ? .regular : pickKind(daily: daily, profile: &profile, random: &random)
        let checkNumber = 1_000 + random.nextInt(upperBound: 9_000)
        let number = String(checkNumber)
        let cashier = support
            ? language.text(russian: "Друг на смене", english: "A friend on duty", ukrainian: "Друг на зміні")
            : pick(
                content.cashiers,
                random: &random,
                fallback: language.text(russian: "Вселенная", english: "The Universe", ukrainian: "Всесвіт")
            )
        let themedPrediction = pool.map {
            pickPrediction(from: $0.predictions, profile: &profile, now: now, random: &random)
        }
        let document: ReceiptDocument

        switch kind {
        case .regular:
            let count = 4 + random.nextInt(upperBound: 2)
            let festive = !support && profile.settings.receiptTheme == .automatic
                ? festiveItems(store: store, at: now, number: checkNumber) : []
            let items = pickItems(count: count, probeTheme: probeTheme, pool: pool?.items, profile: &profile,
                                  festiveItems: festive, random: &random)
            let pickedPrediction = themedPrediction ?? pickPrediction(profile: &profile, now: now, random: &random)
            document = ReceiptDocument(
                createdAt: now,
                kind: .regular,
                isDaily: daily,
                shop: pool?.shop ?? pick(
                    content.shops,
                    random: &random,
                    fallback: language.text(russian: "Киоск случайностей", english: "Kiosk of Coincidences", ukrainian: "Кіоск випадковостей")
                ),
                cashier: cashier,
                number: number,
                dateText: ReceiptDates.receiptDate(now, language: language),
                items: items,
                notices: [],
                total: support ? language.text(russian: "один шаг за раз", english: "one step at a time", ukrainian: "один крок за раз") : pick(
                    content.moods,
                    random: &random,
                    fallback: language.text(russian: "терпимо", english: "acceptable", ukrainian: "терпимо")
                ),
                payment: support
                    ? language.text(russian: "не требуется", english: "not required", ukrainian: "не потрібна")
                    : language.text(russian: "принято без понимания", english: "accepted without understanding", ukrainian: "прийнято без розуміння"),
                prediction: pickedPrediction.text,
                footer: support ? language.text(
                    russian: "Можно идти в своём темпе.", english: "Go at your own pace.", ukrainian: "Можна йти у своєму темпі."
                ) : language.text(
                    russian: "Спасибо, что выбрали случайность.",
                    english: "Thank you for choosing chance.", ukrainian: "Дякуємо, що обрали випадковість."
                ),
                language: language
            )
            recordGenerated(daily: daily, tone: pickedPrediction.tone, kind: .regular, now: now, profile: &profile)

        case .paymentDeclined:
            let count = 3 + random.nextInt(upperBound: 2)
            let reason = pick(
                declineReasons,
                random: &random,
                fallback: language.text(russian: "касса передумала", english: "the register changed its mind", ukrainian: "каса передумала")
            )
            document = ReceiptDocument(
                createdAt: now,
                kind: kind,
                isDaily: daily,
                shop: pool?.shop ?? language.text(russian: "Терминал отказанных операций", english: "Declined Transactions Terminal", ukrainian: "Термінал відхилених операцій"),
                cashier: cashier,
                number: number,
                dateText: ReceiptDates.receiptDate(now, language: language),
                items: pickItems(count: count, probeTheme: probeTheme, pool: pool?.items, profile: &profile, random: &random),
                notices: [
                    language.text(russian: "ОПЛАТА ОТКЛОНЕНА", english: "PAYMENT DECLINED", ukrainian: "ОПЛАТУ ВІДХИЛЕНО"),
                    "\(language.text(russian: "ПРИЧИНА", english: "REASON", ukrainian: "ПРИЧИНА")): \(reason)"
                ],
                total: language.text(russian: "действие не требуется", english: "no action required", ukrainian: "дія не потрібна"),
                payment: nil,
                prediction: themedPrediction?.text ?? pickRarePrediction(kind: kind, profile: &profile, random: &random),
                footer: language.text(
                    russian: "Спасибо, что не оплатили лишнее.",
                    english: "Thank you for not paying for the unnecessary.", ukrainian: "Дякуємо, що не оплатили зайве."
                ),
                language: language
            )
            recordGenerated(daily: daily, tone: nil, kind: kind, now: now, profile: &profile)

        case .fateRefund:
            let count = 3 + random.nextInt(upperBound: 2)
            document = ReceiptDocument(
                createdAt: now,
                kind: kind,
                isDaily: daily,
                shop: pool?.shop ?? language.text(russian: "Отдел возврата судьбы", english: "Fate Returns Department", ukrainian: "Відділ повернення долі"),
                cashier: cashier,
                number: number,
                dateText: ReceiptDates.receiptDate(now, language: language),
                items: pickItems(count: count, probeTheme: probeTheme, pool: pool?.items, profile: &profile, price: "-0.00", random: &random),
                notices: [language.text(russian: "ВОЗВРАТ СУДЬБЫ", english: "FATE REFUND", ukrainian: "ПОВЕРНЕННЯ ДОЛІ")],
                total: language.text(russian: "тревога возвращена поставщику", english: "anxiety returned to supplier", ukrainian: "тривогу повернуто постачальнику"),
                payment: language.text(russian: "аннулировано без объяснений", english: "voided without explanation", ukrainian: "анульовано без пояснень"),
                prediction: themedPrediction?.text ?? pickRarePrediction(kind: kind, profile: &profile, random: &random),
                footer: language.text(russian: "Спасибо, что сохранили чек.", english: "Thank you for keeping the receipt.", ukrainian: "Дякуємо, що зберегли чек."),
                language: language
            )
            recordGenerated(daily: daily, tone: nil, kind: kind, now: now, profile: &profile)

        case .future:
            let futureDate = Calendar.current.date(
                byAdding: .minute,
                value: (1 + random.nextInt(upperBound: 7)) * 1_440 + 10 + random.nextInt(upperBound: 240),
                to: now
            ) ?? now
            document = ReceiptDocument(
                createdAt: now,
                kind: kind,
                isDaily: daily,
                shop: pool?.shop ?? language.text(russian: "Касса из будущего", english: "Checkout from the Future", ukrainian: "Каса з майбутнього"),
                cashier: cashier,
                number: number,
                dateText: ReceiptDates.receiptDate(futureDate, language: language),
                items: pickItems(count: 4, probeTheme: probeTheme, pool: pool?.items, profile: &profile, random: &random),
                notices: [
                    language.text(russian: "ЧЕК ИЗ БУДУЩЕГО", english: "RECEIPT FROM THE FUTURE", ukrainian: "ЧЕК ІЗ МАЙБУТНЬОГО"),
                    language.text(
                        russian: "ПОМЕТКА: документ прибыл раньше владельца",
                        english: "NOTE: document arrived before its owner", ukrainian: "ПРИМІТКА: документ прибув раніше за власника"
                    )
                ],
                total: language.text(russian: "будет понятнее позже", english: "it will make sense later", ukrainian: "згодом стане зрозуміліше"),
                payment: nil,
                prediction: themedPrediction?.text ?? pickRarePrediction(kind: kind, profile: &profile, random: &random),
                footer: language.text(
                    russian: "Спасибо, что дождались заранее.",
                    english: "Thank you for waiting ahead of schedule.", ukrainian: "Дякуємо, що дочекалися заздалегідь."
                ),
                language: language
            )
            recordGenerated(daily: daily, tone: nil, kind: kind, now: now, profile: &profile)

        case .serviceDocument:
            let items = pool.map {
                pickItems(count: 2, probeTheme: nil, pool: $0.items, profile: &profile, random: &random)
            } ?? (0..<2).map { _ in
                let value = pick(
                    serviceActs,
                    random: &random,
                    fallback: language.text(russian: "факт принят к сведению", english: "fact acknowledged", ukrainian: "факт узято до відома")
                )
                return ReceiptItem(displayName: value, price: "0.00")
            }
            let basis = pick(
                content.rareNotes,
                random: &random,
                fallback: language.text(russian: "касса моргнула первой", english: "the register blinked first", ukrainian: "каса моргнула першою")
            )
            document = ReceiptDocument(
                createdAt: now,
                kind: kind,
                isDaily: daily,
                shop: pool?.shop ?? language.text(russian: "Служебный отдел Вселенной", english: "Universe Service Department", ukrainian: "Службовий відділ Всесвіту"),
                cashier: cashier,
                number: number,
                dateText: ReceiptDates.receiptDate(now, language: language),
                items: items,
                notices: [
                    language.text(russian: "СЛУЖЕБНЫЙ ДОКУМЕНТ", english: "SERVICE DOCUMENT", ukrainian: "СЛУЖБОВИЙ ДОКУМЕНТ"),
                    "\(language.text(russian: "ОСНОВАНИЕ", english: "BASIS", ukrainian: "ПІДСТАВА")): \(basis)"
                ],
                total: language.text(russian: "акт принят к сведению", english: "report acknowledged", ukrainian: "акт узято до відома"),
                payment: nil,
                prediction: themedPrediction?.text ?? pickRarePrediction(kind: kind, profile: &profile, random: &random),
                footer: language.text(
                    russian: "Подпись: Дежурная вероятность.",
                    english: "Signed: Probability on Duty.", ukrainian: "Підпис: Чергова ймовірність."
                ),
                language: language
            )
            recordGenerated(daily: daily, tone: nil, kind: kind, now: now, profile: &profile)

        case .classified:
            let items = pool.map {
                pickItems(count: 4, probeTheme: nil, pool: $0.items, profile: &profile, random: &random)
            } ?? (0..<4).map { _ in
                let value = pick(
                    classifiedLines,
                    random: &random,
                    fallback: language.text(russian: "[ДАННЫЕ СКРЫТЫ]", english: "[DATA REDACTED]", ukrainian: "[ДАНІ ПРИХОВАНО]")
                )
                return ReceiptItem(displayName: value, price: "0.00")
            }
            document = ReceiptDocument(
                createdAt: now,
                kind: kind,
                isDaily: daily,
                shop: pool?.shop ?? language.text(russian: "Архив закрытых чеков", english: "Classified Receipt Archive", ukrainian: "Архів закритих чеків"),
                cashier: cashier,
                number: number,
                dateText: ReceiptDates.receiptDate(now, language: language),
                items: items,
                notices: [
                    language.text(russian: "ДОКУМЕНТ НЕ ДЛЯ ВАС", english: "DOCUMENT NOT FOR YOU", ukrainian: "ДОКУМЕНТ НЕ ДЛЯ ВАС"),
                    language.text(russian: "ДОСТУП: частичный", english: "ACCESS: partial", ukrainian: "ДОСТУП: частковий")
                ],
                total: language.text(russian: "достаточно знать главное", english: "the essential part is enough", ukrainian: "достатньо знати головне"),
                payment: nil,
                prediction: themedPrediction?.text ?? pickRarePrediction(kind: kind, profile: &profile, random: &random),
                footer: language.text(
                    russian: "Спасибо, что не вскрыли лишнее.",
                    english: "Thank you for not opening anything unnecessary.", ukrainian: "Дякуємо, що не відкрили зайвого."
                ),
                language: language
            )
            recordGenerated(daily: daily, tone: nil, kind: kind, now: now, profile: &profile)
        }

        return store.issue(document)
    }

    public func makeOffers<R: OracleRandomSource>(
        for receipt: ReceiptDocument,
        profile: OracleProfile,
        random: inout R
    ) -> [ReceiptOffer] {
        guard !receipt.isRegisterAnswer, !receipt.isWishReceipt, !profile.settings.supportModeEnabled,
              !content.themes.isEmpty else { return [] }
        let existing = Set(receipt.items.map(\.canonicalName))
        var availableThemes = content.themes
        var offers: [ReceiptOffer] = []

        while !availableThemes.isEmpty && offers.count < 2 {
            let weightedThemes = availableThemes.map { theme in
                (theme, max(1, 10 + (profile.themeScores[theme.key] ?? 0) * 3))
            }
            let theme = weightedPick(weightedThemes, random: &random) ?? availableThemes[0]
            availableThemes.removeAll { $0.key == theme.key }
            let choices = (theme.items.positive + theme.items.neutral).filter {
                !existing.contains($0) && !offers.map(\.canonicalName).contains($0)
            }
            guard !choices.isEmpty else { continue }
            let item = pick(choices, random: &random, fallback: choices[0])
            let discount = random.nextInt(upperBound: 100) < 78
                ? 15 + random.nextInt(upperBound: 9) * 5
                : 0
            offers.append(ReceiptOffer(
                displayName: item,
                canonicalName: item,
                themeKey: theme.key,
                discountPercent: discount
            ))
        }
        return offers
    }

    public func recordAcceptedOffer(_ offer: ReceiptOffer, profile: inout OracleProfile) {
        profile.remember(offer.canonicalName, at: \.likedItems, limit: 30)
        profile.remember(offer.canonicalName, at: \.recentItems, limit: 45)
        profile.themeScores[offer.themeKey] = clampedThemeScore((profile.themeScores[offer.themeKey] ?? 0) + 3)
    }

    public func recordCanceledItem(_ item: ReceiptItem, receipt: ReceiptDocument, profile: inout OracleProfile) {
        profile.remember(item.canonicalName, at: \.returnedItems, limit: 30)
        profile.remember(item.canonicalName, at: \.recentItems, limit: 45)
        if let theme = content.theme(containing: item.canonicalName) ?? inferTheme(from: receipt) {
            profile.themeScores[theme.key] = clampedThemeScore((profile.themeScores[theme.key] ?? 0) - 3)
        }
    }

    public func recordShare(of receipt: ReceiptDocument, profile: inout OracleProfile) {
        profile.shareCount += 1
        guard !receipt.isRegisterAnswer, !receipt.isWishReceipt else { return }
        if receipt.kind.isRare { profile.rareShareCount += 1 }
        if let tone = content.tone(ofPrediction: receipt.prediction) {
            profile.sharedToneCounts[tone.rawValue, default: 0] += 1
        }
        if let theme = inferTheme(from: receipt) {
            profile.themeScores[theme.key] = clampedThemeScore((profile.themeScores[theme.key] ?? 0) + 2)
        }
    }

    private func pickKind<R: OracleRandomSource>(
        daily: Bool,
        profile: inout OracleProfile,
        random: inout R
    ) -> ReceiptKind {
        var chance = daily ? 8 : 7
        if profile.extraReceiptCount >= 5 { chance -= 1 }
        if profile.shareCount >= 3 { chance -= 1 }
        chance = max(5, chance)
        guard random.nextInt(upperBound: chance) == 0 else { return .regular }

        let allowed = ReceiptKind.rareCases.filter { !profile.recentRareKinds.contains($0.rawValue) }
        let choices = allowed.isEmpty ? ReceiptKind.rareCases : allowed
        let selected = pick(choices, random: &random, fallback: .paymentDeclined)
        profile.remember(selected.rawValue, at: \.recentRareKinds, limit: 2)
        return selected
    }

    private func pickProbeTheme<R: OracleRandomSource>(
        profile: inout OracleProfile,
        now: Date,
        random: inout R
    ) -> ContentTheme? {
        let weighted = content.themes.map { theme in
            var weight = 10 + (profile.themeScores[theme.key] ?? 0) * 3 + timeBonus(for: theme.key, now: now)
            if profile.recentThemes.contains(theme.key) { weight = max(3, weight / 4) }
            return (theme, max(1, weight))
        }
        let themeWeight = weighted.reduce(0) { $0 + $1.1 }
        guard themeWeight > 0, random.nextInt(upperBound: 125 + themeWeight) >= 125 else { return nil }
        guard let selected = weightedPick(weighted, random: &random) else { return nil }
        profile.remember(selected.key, at: \.recentThemes, limit: min(2, max(0, content.themes.count - 1)))
        return selected
    }

    private func pickItems<R: OracleRandomSource>(
        count: Int,
        probeTheme: ContentTheme?,
        pool: ToneBuckets?,
        profile: inout OracleProfile,
        price: String = "0.00",
        festiveItems: [String] = [],
        random: inout R
    ) -> [ReceiptItem] {
        var selected: [String] = []
        let buckets = pool ?? content.items
        let target = min(count, Set(buckets.all).count)
        var attempts = 0
        while selected.count < target && attempts < target * 20 {
            let tone = weightedTone(weights: [.positive: 25, .neutral: 55, .negative: 20], buckets: buckets, random: &random)
            let options = buckets[tone].allSatisfy(selected.contains) ? buckets.all : buckets[tone]
            if let item = weightedItem(from: options, excluding: selected, profile: profile, random: &random) {
                selected.append(item)
            }
            attempts += 1
        }

        if let theme = probeTheme, !theme.items.isEmpty {
            let wantsDiscount = !theme.items.positive.isEmpty && random.nextInt(upperBound: 100) < 45
            let preferred = wantsDiscount ? theme.items.positive : theme.items[theme.items.neutral.isEmpty ? .positive : .neutral]
            if let probe = weightedItem(from: preferred, excluding: selected, profile: profile, random: &random) {
                let display = wantsDiscount
                    ? "\(language.text(russian: "Скидка", english: "Discount", ukrainian: "Знижка")): \(probe)"
                    : probe
                if selected.count >= target, !selected.isEmpty {
                    selected[random.nextInt(upperBound: selected.count)] = display
                } else {
                    selected.append(display)
                }
            }
        }

        for (index, item) in festiveItems.prefix(selected.count).enumerated() {
            selected[selected.count - 1 - index] = item
        }
        let visible = Array(selected.prefix(count))
        for item in visible.reversed() {
            profile.remember(item, at: \.recentItems, limit: 45)
        }
        return visible.map {
            ReceiptItem(
                displayName: $0,
                canonicalName: $0
                    .replacingOccurrences(of: "Скидка: ", with: "")
                    .replacingOccurrences(of: "Discount: ", with: "")
                    .replacingOccurrences(of: "Знижка: ", with: ""),
                price: price
            )
        }
    }

    private func weightedItem<R: OracleRandomSource>(
        from values: [String],
        excluding selected: [String],
        profile: OracleProfile,
        random: inout R
    ) -> String? {
        let candidates = values.filter { !selected.contains($0) }
        let weighted = candidates.map { item -> (String, Int) in
            let recentIndex = profile.recentItems.firstIndex(of: item)
            var weight = recentIndex.map { min(100, 20 + $0 * 5) } ?? 100
            if let index = profile.returnedItems.firstIndex(of: item) {
                weight = min(weight, min(100, 8 + index * 6))
            }
            if let index = profile.likedItems.firstIndex(of: item) {
                weight = min(130, weight + max(8, 24 - index * 3))
            }
            return (item, weight)
        }
        return weightedPick(weighted, random: &random)
    }

    private func pickPrediction<R: OracleRandomSource>(
        from pool: ToneBuckets? = nil,
        profile: inout OracleProfile,
        now: Date,
        random: inout R
    ) -> (text: String, tone: Tone) {
        var weights: [Tone: Int] = [.positive: 35, .neutral: 50, .negative: 15]
        if let favorite = favoriteSharedTone(profile: profile) {
            weights[favorite, default: 0] += favorite == .negative ? 8 : 12
        }
        let hour = Calendar.current.component(.hour, from: now)
        if (6...10).contains(hour) { weights[.positive, default: 0] += 8 }
        if hour >= 22 || hour <= 4 { weights[.neutral, default: 0] += 8 }
        if profile.extraReceiptCount >= 5 { weights[.neutral, default: 0] += 6 }
        weights[.negative] = min(weights[.negative] ?? 0, 25)

        let buckets = pool ?? content.predictions
        // Themed and supportive pools can be smaller than the 30-entry history.
        // Always leave at least one candidate outside the exclusion window.
        let window = pool == nil ? 30 : max(0, Set(buckets.all).count - 1)
        let excluded = Set(profile.recentPredictions.prefix(window))
        var tone = weightedTone(weights: weights, buckets: buckets, random: &random)
        var candidates = buckets[tone].filter { !excluded.contains($0) }
        if candidates.isEmpty {
            for fallbackTone in Tone.allCases where fallbackTone != tone {
                let fallback = buckets[fallbackTone].filter { !excluded.contains($0) }
                if !fallback.isEmpty {
                    tone = fallbackTone
                    candidates = fallback
                    break
                }
            }
        }
        if candidates.isEmpty { candidates = buckets[tone] }
        let text = pick(
            candidates,
            random: &random,
            fallback: language.text(
                russian: "Не ищи знак. Ты уже держишь чек.",
                english: "Do not look for a sign. You are already holding the receipt.", ukrainian: "Не шукай знак. Ти вже тримаєш чек."
            )
        )
        profile.remember(text, at: \.recentPredictions, limit: 30)
        return (text, tone)
    }

    private func pickRarePrediction<R: OracleRandomSource>(
        kind: ReceiptKind,
        profile: inout OracleProfile,
        random: inout R
    ) -> String {
        let values: [String]
        switch kind {
        case .paymentDeclined: values = content.paymentDeclinedPredictions
        case .fateRefund: values = content.fateRefundPredictions
        case .future: values = content.futurePredictions
        case .serviceDocument: values = content.serviceDocumentPredictions
        case .classified: values = content.classifiedPredictions
        case .regular: values = content.predictions.all
        }
        let recent = profile.recentRarePredictions[kind.rawValue] ?? []
        let candidates = values.filter { !recent.contains($0) }
        let text = pick(
            candidates.isEmpty ? values : candidates,
            random: &random,
            fallback: language.text(
                russian: "Касса просит сохранить спокойствие.",
                english: "The register asks you to remain calm.", ukrainian: "Каса просить зберігати спокій."
            )
        )
        var updated = recent.filter { $0 != text }
        updated.insert(text, at: 0)
        profile.recentRarePredictions[kind.rawValue] = Array(updated.prefix(min(10, max(0, values.count - 1))))
        return text
    }

    private func recordGenerated(
        daily: Bool,
        tone: Tone?,
        kind: ReceiptKind,
        now: Date,
        profile: inout OracleProfile
    ) {
        if daily { profile.dailyReceiptCount += 1 } else { profile.extraReceiptCount += 1 }
        if let tone { profile.generatedToneCounts[tone.rawValue, default: 0] += 1 }
        if kind.isRare {
            profile.rareReceiptCount += 1
            var progress = profile.anomaly(for: kind)
            progress.count += 1
            progress.lastDate = ReceiptDates.receiptDate(now, language: language)
            profile.anomalies[kind.rawValue] = progress
        }
    }

    private func favoriteSharedTone(profile: OracleProfile) -> Tone? {
        let values = Tone.allCases.map { ($0, profile.sharedToneCounts[$0.rawValue] ?? 0) }
        guard let maximum = values.map(\.1).max(), maximum >= 2 else { return nil }
        let winners = values.filter { $0.1 == maximum }
        return winners.count == 1 ? winners[0].0 : nil
    }

    private func weightedTone<R: OracleRandomSource>(
        weights: [Tone: Int],
        buckets: ToneBuckets,
        random: inout R
    ) -> Tone {
        let available = Tone.allCases.filter { !buckets[$0].isEmpty }.map { ($0, max(0, weights[$0] ?? 0)) }
        return weightedPick(available, random: &random) ?? .neutral
    }

    private func weightedPick<T, R: OracleRandomSource>(_ values: [(T, Int)], random: inout R) -> T? {
        let total = values.reduce(0) { $0 + max(0, $1.1) }
        guard total > 0 else { return nil }
        var ticket = random.nextInt(upperBound: total)
        for (value, weight) in values {
            ticket -= max(0, weight)
            if ticket < 0 { return value }
        }
        return values.last?.0
    }

    private func pick<T, R: OracleRandomSource>(
        _ values: [T],
        random: inout R,
        fallback: T
    ) -> T {
        guard !values.isEmpty else { return fallback }
        return values[random.nextInt(upperBound: values.count)]
    }

    private func inferTheme(from receipt: ReceiptDocument) -> ContentTheme? {
        let scores = content.themes.map { theme in
            (theme, receipt.items.filter { theme.items.all.contains($0.canonicalName) }.count)
        }
        guard let maximum = scores.map(\.1).max(), maximum > 0 else { return nil }
        let winners = scores.filter { $0.1 == maximum }
        return winners.count == 1 ? winners[0].0 : nil
    }

    private func clampedThemeScore(_ value: Int) -> Int {
        min(8, max(-4, value))
    }

    private func timeBonus(for theme: String, now: Date) -> Int {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        let weekday = calendar.component(.weekday, from: now)
        let isWeekday = weekday != 1 && weekday != 7
        switch theme {
        case "office" where isWeekday && (9...18).contains(hour): return 5
        case "school" where isWeekday && (7...15).contains(hour): return 4
        case "student" where (isWeekday && (10...22).contains(hour)) || hour >= 23 || hour <= 2: return 4
        case "gaming" where hour >= 19 || hour <= 2 || !isWeekday: return 5
        default: return 0
        }
    }
}
