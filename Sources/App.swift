
import SwiftUI
import PhotosUI
import AVFoundation
import UIKit

@main
struct BuckMeApp: App {
    @AppStorage("buckme_theme") private var theme = "system"
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                BuckMeHome()
                    .preferredColorScheme(theme == "clair" ? .light : theme == "sombre" ? .dark : nil)

                if showSplash {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(10)
                }
            }
            .task {
                try? await Task.sleep(for: .seconds(1.7))
                withAnimation(.easeOut(duration: 0.35)) {
                    showSplash = false
                }
            }
        }
    }
}

struct SplashView: View {
    var body: some View {
        ZStack {
            Color(red: 0.39, green: 0.10, blue: 0.80)
                .ignoresSafeArea()

            VStack(spacing: 7) {
                Image("BuckMeSplashLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 86, height: 86)
                Text("buckme")
                    .font(.system(size: 28, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}

enum BuckMeTheme {
    static let purple = Color(red: 0.39, green: 0.10, blue: 0.80)
    static let purpleDark = Color(red: 0.15, green: 0.03, blue: 0.28)
    static let background = Color(uiColor: .systemGroupedBackground)
}

struct BudgetAccount: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var balance: Double
    var locked: Bool = false
    var icon: String = "creditcard.fill"
    var color: String = "purple"
}

struct BudgetTransaction: Identifiable, Codable, Hashable {
    var id = UUID()
    var accountID: UUID
    var title: String
    var amount: Double
    var date: Date = Date()
    var note: String = ""
}

final class BudgetStore: ObservableObject {
    static let shared = BudgetStore()

    @Published var accounts: [BudgetAccount] {
        didSet { saveAccounts() }
    }

    @Published var transactions: [BudgetTransaction] {
        didSet { saveTransactions() }
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: "buckme_accounts"),
           let decoded = try? JSONDecoder().decode([BudgetAccount].self, from: data) {
            accounts = decoded
        } else {
            accounts = [
                BudgetAccount(name: "Compte courant", balance: 0, icon: "creditcard.fill"),
                BudgetAccount(name: "Épargne familiale", balance: 0, locked: true, icon: "lock.fill")
            ]
        }

        if let data = UserDefaults.standard.data(forKey: "buckme_transactions"),
           let decoded = try? JSONDecoder().decode([BudgetTransaction].self, from: data) {
            transactions = decoded
        } else {
            transactions = []
        }

        if transactions.isEmpty,
           let i = accounts.firstIndex(where: { $0.name == "Compte courant" && $0.balance == 100 }) {
            accounts[i].balance = 0
            saveAccounts()
        }
    }

    func deleteAccount(_ id: UUID) {
        accounts.removeAll { $0.id == id }
        transactions.removeAll { $0.accountID == id }
    }

    func addTransaction(accountID: UUID, title: String, amount: Double, note: String = "") {
        guard let i = accounts.firstIndex(where: { $0.id == accountID }) else { return }
        guard !accounts[i].locked || amount >= 0 else { return }
        accounts[i].balance += amount
        transactions.insert(
            BudgetTransaction(accountID: accountID, title: title, amount: amount, note: note),
            at: 0
        )
        BuckMeSound.success()
    }

    func removeTransaction(_ transaction: BudgetTransaction) {
        guard let i = accounts.firstIndex(where: { $0.id == transaction.accountID }) else { return }
        if accounts[i].locked && transaction.amount < 0 { return }
        accounts[i].balance -= transaction.amount
        transactions.removeAll { $0.id == transaction.id }
    }

    private func saveAccounts() {
        if let data = try? JSONEncoder().encode(accounts) {
            UserDefaults.standard.set(data, forKey: "buckme_accounts")
        }
    }

    private func saveTransactions() {
        if let data = try? JSONEncoder().encode(transactions) {
            UserDefaults.standard.set(data, forKey: "buckme_transactions")
        }
    }
}

struct BuckMeHome: View {
    @StateObject private var store = BudgetStore.shared
    @AppStorage("buckme_name") private var name = "Jason & Lucia"
    @AppStorage("buckme_theme") private var theme = "system"
    @State private var showAdd = false
    @State private var toDelete: BudgetAccount?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    ForEach(store.accounts) { account in
                        NavigationLink {
                            AccountDetailView(accountID: account.id)
                        } label: {
                            AccountCard(account: account)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Supprimer le compte", systemImage: "trash", role: .destructive) {
                                toDelete = account
                            }
                        }
                    }

                    NavigationLink { HistoryView() } label: {
                        HomeRow(icon: "clock.arrow.circlepath", title: "Historique",
                                subtitle: "Toutes les transactions")
                    }
                    NavigationLink { PerksView() } label: {
                        HomeRow(icon: "star.fill", title: "Avantages",
                                subtitle: "Réductions débloquées")
                    }
                    NavigationLink { ATMView() } label: {
                        HomeRow(icon: "mappin.and.ellipse", title: "Trouver un distributeur",
                                subtitle: "Définir l'itinéraire vers le plus proche")
                    }
                    NavigationLink { FAQView() } label: {
                        HomeRow(icon: "questionmark.circle.fill", title: "FAQ",
                                subtitle: "Tout savoir sur BuckMe")
                    }
                    NavigationLink { FamilyVideoView() } label: {
                        HomeRow(icon: "play.rectangle.fill", title: "Vidéo Épargne familiale",
                                subtitle: "Découvrez l'épargne")
                    }

                    Button {
                        showAdd = true
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Ajouter un compte")
                                .fontWeight(.bold)
                            Spacer()
                        }
                        .padding(17)
                        .modifier(LiquidGlassButton())
                    }
                    .buttonStyle(.plain)
                }
                .padding(18)
            }
            .background(BuckMeTheme.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("buckme")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(BuckMeTheme.purple)
                        .fixedSize()
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { ProfileView() } label: {
                        Image(systemName: "person.fill")
                    }
                    .accessibilityLabel("Profil")
                }
            }
            .sheet(isPresented: $showAdd) {
                AddAccountView()
            }
            .alert("Supprimer ce compte ?", isPresented: Binding(
                get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }
            ), presenting: toDelete) { account in
                Button("Supprimer", role: .destructive) { store.deleteAccount(account.id) }
                Button("Annuler", role: .cancel) {}
            } message: { account in
                Text("« \(account.name) » et ses transactions seront effacés.")
            }
            .onAppear {
                restoreAppIcon()
            }
        }
    }

    private func restoreAppIcon() {
        guard UIApplication.shared.supportsAlternateIcons,
              UIApplication.shared.alternateIconName != nil else { return }
        UIApplication.shared.setAlternateIconName(nil) { _ in }
    }
}

let accountColors: [(id: String, color: Color)] = [
    ("purple", BuckMeTheme.purple), ("blue", .blue), ("teal", .teal), ("green", .green),
    ("orange", .orange), ("red", .red), ("pink", .pink), ("black", Color(white: 0.18))
]

let accountIcons = ["creditcard.fill", "lock.fill", "banknote.fill", "eurosign.circle.fill", "house.fill",
                    "car.fill", "airplane", "gift.fill", "cart.fill", "gamecontroller.fill",
                    "heart.fill", "star.fill", "graduationcap.fill", "pawprint.fill", "fork.knife", "bag.fill"]

extension BudgetAccount {
    var tint: Color { accountColors.first { $0.id == color }?.color ?? BuckMeTheme.purple }
}

struct AccountCard: View {
    let account: BudgetAccount
    @ObservedObject private var store = BudgetStore.shared

    var body: some View {
        HStack(spacing: 14) {
            Mascot(mood: Mood.of(account, store.transactions))
                .frame(width: 78, height: 78)
            VStack(alignment: .trailing, spacing: 8) {
                Text(money(account.balance))
                    .font(.system(size: 29, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Label(account.name, systemImage: account.icon)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(.white)
        .padding(17)
        .frame(maxWidth: .infinity, minHeight: 126)
        .background(LinearGradient(colors: [account.tint, account.tint.opacity(0.75)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

/// L'humeur dépend du solde et de la dernière transaction du compte.
enum Mood {
    case endormi, content, ravi, inquiet, choque, triste

    static func of(_ account: BudgetAccount, _ all: [BudgetTransaction]) -> Mood {
        if account.balance < 0 { return .triste }
        if let last = all.first(where: { $0.accountID == account.id }) {
            if last.amount < 0 {
                let before = account.balance - last.amount
                return -last.amount >= before * 0.3 ? .choque : .inquiet
            }
            return .ravi
        }
        if account.balance == 0 { return .endormi }
        return account.balance < 50 ? .inquiet : .content
    }

    var phrase: String {
        switch self {
        case .endormi: return "Zzz… j'attends tes premiers sous."
        case .content: return "Tout va bien !"
        case .ravi: return "Youpi, de l'argent en plus !"
        case .inquiet: return "Hmm, on fait attention…"
        case .choque: return "Oh ! Grosse dépense !"
        case .triste: return "On est dans le rouge…"
        }
    }
}

/// Petite graine grise avec une pousse sur la tête.
struct Mascot: View {
    let mood: Mood

    var body: some View {
        Canvas { ctx, size in
            let u = min(size.width, size.height) / 100
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: x * u, y: y * u, width: w * u, height: h * u)
            }
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * u, y: y * u) }
            let ink = Color(red: 0.24, green: 0.14, blue: 0.08)
            let line = StrokeStyle(lineWidth: 3.5 * u, lineCap: .round)
            func curve(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint) {
                var path = Path()
                path.move(to: a)
                path.addQuadCurve(to: b, control: c)
                ctx.stroke(path, with: .color(ink), style: line)
            }

            let droop: CGFloat = (mood == .triste || mood == .endormi) ? 10 : 0
            var stem = Path()
            stem.move(to: pt(50, 28))
            stem.addQuadCurve(to: pt(54, 12 + droop), control: pt(48, 16))
            ctx.stroke(stem, with: .color(.green), style: line)
            ctx.fill(Path(ellipseIn: r(53, 6 + droop, 22, 12)), with: .color(.green))

            ctx.fill(Path(ellipseIn: r(10, 25, 80, 70)),
                     with: .color(Color(white: 0.76)))
            ctx.fill(Path(ellipseIn: r(19, 64, 13, 8)), with: .color(.pink.opacity(0.6)))
            ctx.fill(Path(ellipseIn: r(68, 64, 13, 8)), with: .color(.pink.opacity(0.6)))

            switch mood {
            case .endormi:
                curve(pt(29, 55), pt(35, 60), pt(41, 55))
                curve(pt(59, 55), pt(65, 60), pt(71, 55))
            case .ravi:
                curve(pt(29, 57), pt(35, 46), pt(41, 57))
                curve(pt(59, 57), pt(65, 46), pt(71, 57))
            default:
                let d: CGFloat = mood == .choque ? 14 : 10
                for x in [CGFloat(35), 65] {
                    ctx.fill(Path(ellipseIn: r(x - d / 2, 55 - d / 2, d, d)), with: .color(ink))
                    ctx.fill(Path(ellipseIn: r(x, 55 - d / 3, 3.5, 3.5)), with: .color(.white))
                }
            }
            if mood == .inquiet || mood == .triste {
                curve(pt(28, 47), pt(35, 45), pt(41, 41))
                curve(pt(59, 41), pt(65, 45), pt(72, 47))
            }

            switch mood {
            case .content: curve(pt(41, 70), pt(50, 80), pt(59, 70))
            case .ravi:
                var mouth = Path()
                mouth.move(to: pt(39, 68))
                mouth.addLine(to: pt(61, 68))
                mouth.addQuadCurve(to: pt(39, 68), control: pt(50, 90))
                ctx.fill(mouth, with: .color(ink))
            case .choque: ctx.fill(Path(ellipseIn: r(44, 68, 12, 15)), with: .color(ink))
            case .inquiet: curve(pt(42, 76), pt(50, 72), pt(58, 76))
            case .triste:
                curve(pt(40, 80), pt(50, 68), pt(60, 80))
                ctx.fill(Path(ellipseIn: r(27, 62, 7, 11)), with: .color(.cyan))
            case .endormi: curve(pt(45, 74), pt(50, 77), pt(55, 74))
            }
        }
        .accessibilityLabel(mood.phrase)
    }
}

struct AccountDetailView: View {
    @ObservedObject private var store = BudgetStore.shared
    let accountID: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var showAdd = false
    @State private var showEdit = false
    @State private var confirmDelete = false

    private var account: BudgetAccount? {
        store.accounts.first { $0.id == accountID }
    }

    var body: some View {
        Group {
            if let account {
                ScrollView {
                    VStack(spacing: 15) {
                        VStack(spacing: 6) {
                            Mascot(mood: Mood.of(account, store.transactions))
                                .frame(width: 120, height: 120)
                            Text(Mood.of(account, store.transactions).phrase)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 7) {
                            Label(account.name.uppercased(), systemImage: account.icon)
                                .font(.caption.weight(.bold))
                                .opacity(0.7)
                            Text(money(account.balance))
                                .font(.system(size: 42, weight: .bold, design: .rounded))
                            Text(account.locked ? "Argent épargné" : "Compte disponible")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .modifier(LiquidGlassCard())

                        Button {
                            showAdd = true
                        } label: {
                            ActionRow("Ajouter une transaction", "plus.circle.fill")
                        }
                        .buttonStyle(.plain)

                        Button {
                            showEdit = true
                        } label: {
                            ActionRow("Modifier le compte", "pencil")
                        }
                        .buttonStyle(.plain)

                        let tx = store.transactions.filter { $0.accountID == accountID }
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Transactions")
                                .font(.headline)
                                .padding(.bottom, 8)
                            if tx.isEmpty {
                                Text("Aucune transaction")
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 12)
                            } else {
                                ForEach(tx) { item in
                                    TransactionRow(item: item)
                                }
                            }
                        }
                        .padding(18)
                        .modifier(LiquidGlassCard())

                        Button("Supprimer le compte", systemImage: "trash", role: .destructive) {
                            confirmDelete = true
                        }
                        .padding(.top, 8)
                    }
                    .padding(18)
                }
                .background(BuckMeTheme.background)
            }
        }
        .alert("Supprimer ce compte ?", isPresented: $confirmDelete) {
            Button("Supprimer", role: .destructive) {
                dismiss()
                store.deleteAccount(accountID)
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le compte et ses transactions seront effacés.")
        }
        .navigationTitle(account?.name ?? "Compte")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAdd) {
            AddTransactionView(accountID: accountID)
        }
        .sheet(isPresented: $showEdit) {
            EditAccountView(accountID: accountID)
        }
    }
}

struct AddAccountView: View {
    var body: some View { AccountForm(accountID: nil) }
}

struct EditAccountView: View {
    let accountID: UUID
    var body: some View { AccountForm(accountID: accountID) }
}

struct AccountForm: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = BudgetStore.shared
    let accountID: UUID?
    @State private var name = ""
    @State private var balanceText = ""
    @State private var locked = false
    @State private var icon = "creditcard.fill"
    @State private var color = "purple"

    private let grid = [GridItem(.adaptive(minimum: 44))]

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nom du compte", text: $name)
                if accountID == nil {
                    TextField("Solde initial (€)", text: $balanceText)
                        .keyboardType(.decimalPad)
                }
                Toggle("Compte épargne verrouillé", isOn: $locked)
                Section("Icône") {
                    LazyVGrid(columns: grid, spacing: 10) {
                        ForEach(accountIcons, id: \.self) { symbol in
                            Button { icon = symbol } label: {
                                Image(systemName: symbol)
                                    .frame(width: 42, height: 42)
                                    .background(icon == symbol ? BuckMeTheme.purple.opacity(0.25) : .clear, in: Circle())
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                Section("Couleur") {
                    LazyVGrid(columns: grid, spacing: 10) {
                        ForEach(accountColors, id: \.id) { item in
                            Button { color = item.id } label: {
                                Circle().fill(item.color).frame(width: 34, height: 34)
                                    .overlay {
                                        if color == item.id {
                                            Image(systemName: "checkmark").foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            .navigationTitle(accountID == nil ? "Nouveau compte" : "Personnaliser")
            .onAppear {
                guard let account = store.accounts.first(where: { $0.id == accountID }) else { return }
                name = account.name
                locked = account.locked
                icon = account.icon
                color = account.color
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }
                }
            }
        }
    }

    private func save() {
        let finalName = name.isEmpty ? "Compte" : name
        if let i = store.accounts.firstIndex(where: { $0.id == accountID }) {
            var account = store.accounts[i]
            account.name = finalName
            account.locked = locked
            account.icon = icon
            account.color = color
            store.accounts[i] = account
        } else {
            store.accounts.append(BudgetAccount(name: finalName, balance: parseAmount(balanceText),
                                                locked: locked, icon: icon, color: color))
        }
        dismiss()
    }
}

struct HistoryView: View {
    @ObservedObject private var store = BudgetStore.shared

    var body: some View {
        List {
            if store.transactions.isEmpty {
                Text("Aucune transaction").foregroundStyle(.secondary)
            }
            ForEach(store.transactions) { item in
                VStack(alignment: .leading, spacing: 2) {
                    TransactionRow(item: item)
                    Text(store.accounts.first { $0.id == item.accountID }?.name ?? "")
                        .font(.caption).foregroundStyle(.secondary)
                    if !item.note.isEmpty {
                        Text(item.note).font(.caption)
                    }
                }
            }
        }
        .navigationTitle("Historique")
    }
}

struct AddTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = BudgetStore.shared
    let accountID: UUID
    @State private var title = ""
    @State private var amountText = ""
    @State private var kind = "Dépense"
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Libellé", text: $title)
                Picker("Type", selection: $kind) {
                    Text("Dépense").tag("Dépense")
                    Text("Revenu").tag("Revenu")
                }
                TextField("Montant (€)", text: $amountText)
                    .keyboardType(.decimalPad)
                TextField("Note (facultatif)", text: $note)

                Button("Ajouter") {
                    let amount = parseAmount(amountText)
                    let signed = kind == "Dépense" ? -amount : amount
                    store.addTransaction(
                        accountID: accountID,
                        title: title.isEmpty ? kind : title,
                        amount: signed,
                        note: note
                    )
                    dismiss()
                }
                .disabled(parseAmount(amountText) <= 0)
            }
            .navigationTitle("Transaction")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
        }
    }
}

struct TransactionRow: View {
    let item: BudgetTransaction

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.amount >= 0 ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                .foregroundStyle(item.amount >= 0 ? .green : .red)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).fontWeight(.semibold)
                Text(item.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(item.amount >= 0 ? "+" : "")\(money(item.amount))")
                .fontWeight(.bold)
        }
        .padding(.vertical, 9)
    }
}

struct ProfileView: View {
    @AppStorage("buckme_name") private var name = "Jason & Lucia"
    @AppStorage("buckme_theme") private var theme = "system"
    @State private var pickerItem: PhotosPickerItem?
    @AppStorage("buckme_photo") private var photoData = ""

    var body: some View {
        Form {
            Section("Profil") {
                TextField("Nom", text: $name)
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Changer la photo de profil", systemImage: "photo")
                }
            }
            Section("Apparence") {
                Picker("Mode", selection: $theme) {
                    Text("Automatique").tag("system")
                    Text("Clair").tag("clair")
                    Text("Sombre").tag("sombre")
                }
                .pickerStyle(.segmented)
            }
            Section("Gestion du budget") {
                NavigationLink {
                    BudgetOverviewView()
                } label: {
                    Label("Tous mes comptes", systemImage: "wallet.pass.fill")
                }
            }
        }
        .navigationTitle("Profil")
        .onChange(of: pickerItem) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self) else { return }
                photoData = data.base64EncodedString()
            }
        }
    }
}

struct BudgetOverviewView: View {
    @ObservedObject private var store = BudgetStore.shared
    @State private var showAdd = false

    var body: some View {
        List {
            Section("Comptes") {
                ForEach(store.accounts) { account in
                    NavigationLink {
                        AccountDetailView(accountID: account.id)
                    } label: {
                        HStack {
                            Image(systemName: account.icon)
                                .foregroundStyle(BuckMeTheme.purple)
                            Text(account.name)
                            Spacer()
                            Text(money(account.balance)).bold()
                        }
                    }
                    .swipeActions {
                        Button("Supprimer", systemImage: "trash", role: .destructive) {
                            store.deleteAccount(account.id)
                        }
                    }
                }
            }
            Section {
                Button {
                    showAdd = true
                } label: {
                    Label("Ajouter un compte", systemImage: "plus")
                }
            }
        }
        .navigationTitle("Mes comptes")
        .sheet(isPresented: $showAdd) {
            AddAccountView()
        }
    }
}

struct CheckingView: View {
    var body: some View {
        Text("Utilisez le compte depuis l'accueil.")
            .navigationTitle("Compte courant")
    }
}

struct SavingsView: View {
    var body: some View {
        Text("Utilisez l'épargne depuis l'accueil.")
            .navigationTitle("Épargne familiale")
    }
}

struct PerksView: View {
    var body: some View {
        List {
            Section("Avantages") {
                Label("20 % sur les trajets RydeMe", systemImage: "car.fill")
                Label("20 % sur certains garages", systemImage: "house.fill")
                Label("10 % sur les livrées Vice Vinyl", systemImage: "paintbrush.fill")
            }
        }
        .navigationTitle("Avantages")
    }
}

struct ATMView: View {
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "mappin.and.ellipse")
                .font(.system(size: 60))
                .foregroundStyle(BuckMeTheme.purple)
            Text("Trouver un distributeur").font(.title2.bold())
            Text("Définissez une destination vers le distributeur le plus proche.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button {
                BuckMeSound.tap()
            } label: {
                ActionRow("Définir la destination", "location.fill")
            }
            Spacer()
        }
        .padding(20)
        .background(BuckMeTheme.background)
        .navigationTitle("Distributeur")
    }
}

struct FAQView: View {
    var body: some View {
        List {
            DisclosureGroup("Comment fonctionne l'épargne ?") {
                Text("Un compte peut être verrouillé pour reproduire une épargne que vous ne dépensez pas.")
            }
            DisclosureGroup("Comment ajouter une dépense ?") {
                Text("Ouvrez directement un compte puis touchez « Ajouter une transaction ».")
            }
        }
        .navigationTitle("FAQ")
    }
}

struct FamilyVideoView: View {
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "play.rectangle.fill")
                .font(.system(size: 58))
                .foregroundStyle(BuckMeTheme.purple)
            Text("Vidéo Épargne familiale").font(.title2.bold())
            Text("Présentation de l'épargne familiale.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Lire") { BuckMeSound.tap() }
                .buttonStyle(.borderedProminent)
                .tint(BuckMeTheme.purple)
            Spacer()
        }
        .padding(24)
        .navigationTitle("Vidéo")
    }
}

private struct HomeRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3.bold())
                .frame(width: 28)
                .foregroundStyle(BuckMeTheme.purple)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline.weight(.bold))
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
        }
        .padding(17)
        .modifier(LiquidGlassCard())
    }
}

private struct ActionRow: View {
    let title: String
    let icon: String

    init(_ title: String, _ icon: String) {
        self.title = title
        self.icon = icon
    }

    var body: some View {
        HStack {
            Image(systemName: icon)
            Text(title).fontWeight(.bold)
            Spacer()
            Image(systemName: "chevron.right")
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .modifier(LiquidGlassButton())
    }
}

private struct LiquidGlassCard: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
        } else {
            content.background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }
}

private struct LiquidGlassButton: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 18))
        } else {
            content.background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }
}

enum BuckMeSound {
    static func tap() {
        AudioServicesPlaySystemSound(1104)
    }
    static func success() {
        AudioServicesPlaySystemSound(1057)
    }
}

func parseAmount(_ text: String) -> Double {
    let clean = text.filter { !$0.isWhitespace && $0 != "€" }
        .replacingOccurrences(of: ",", with: ".")
    guard let value = Double(clean), value.isFinite, value >= 0 else { return 0 }
    return (value * 100).rounded() / 100
}

func money(_ value: Double) -> String {
    let f = NumberFormatter()
    f.numberStyle = .currency
    f.currencyCode = "EUR"
    f.locale = Locale(identifier: "fr_FR")
    f.maximumFractionDigits = 2
    return f.string(from: NSNumber(value: value)) ?? "0,00 €"
}
