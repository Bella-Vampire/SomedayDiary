import SwiftUI
import UserNotifications
import Combine

// MARK: - 모델

struct FutureLetter: Identifiable, Codable {
    let id: UUID
    let createdAt: Date
    let openAt: Date
    let title: String
    let content: String
    var isFavorite: Bool   // ❤️ 즐겨찾기 여부
    
    init(id: UUID = UUID(),
         createdAt: Date = Date(),
         openAt: Date,
         title: String,
         content: String,
         isFavorite: Bool = false) {
        self.id = id
        self.createdAt = createdAt
        self.openAt = openAt
        self.title = title
        self.content = content
        self.isFavorite = isFavorite
    }
    
    enum CodingKeys: String, CodingKey {
        case id, createdAt, openAt, title, content, isFavorite
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        openAt = try c.decode(Date.self, forKey: .openAt)
        title = try c.decode(String.self, forKey: .title)
        content = try c.decode(String.self, forKey: .content)
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
    }
    
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(openAt, forKey: .openAt)
        try c.encode(title, forKey: .title)
        try c.encode(content, forKey: .content)
        try c.encode(isFavorite, forKey: .isFavorite)
    }
}

// MARK: - 앱 공통 색상

extension Color {
    static let appBackground = Color(red: 0.97, green: 0.98, blue: 1.00)
    static let appNavy       = Color(red: 0.11, green: 0.18, blue: 0.31)
    static let appAccent     = appNavy
}

// MARK: - 알림 매니저

final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}
    
    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if let error = error {
                print("알림 권한 에러:", error)
            } else {
                print("알림 권한:", granted)
            }
        }
    }
    
    func scheduleNotification(for letter: FutureLetter) {
        let content = UNMutableNotificationContent()
        content.title = "미래의 편지가 도착했어요"
        content.body = "「\(letter.title)」를 열어볼 수 있어요."
        content.sound = .default
        
        let triggerDate = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: letter.openAt
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: false)
        
        let request = UNNotificationRequest(
            identifier: letter.id.uuidString,
            content: content,
            trigger: trigger
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("알림 스케줄 실패:", error)
            }
        }
    }
}

// MARK: - 뷰모델

final class FutureDiaryViewModel: ObservableObject {
    @Published var letters: [FutureLetter] = []
    
    private let storageKey = "future_diary_letters_v1"
    
    init() {
        loadLetters()
    }
    
    func addLetter(title: String, content: String, openAt: Date) {
        let letter = FutureLetter(
            openAt: openAt,
            title: title,
            content: content,
            isFavorite: false
        )
        
        letters.append(letter)
        sortLetters()
        
        saveLetters()
        NotificationManager.shared.scheduleNotification(for: letter)
    }
    
    func deleteLetters(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        letters.removeAll { ids.contains($0.id) }
        saveLetters()
    }
    
    func toggleFavorite(for letter: FutureLetter) {
        guard let index = letters.firstIndex(where: { $0.id == letter.id }) else { return }
        letters[index].isFavorite.toggle()
        sortLetters()
        saveLetters()
    }
    
    func canOpen(_ letter: FutureLetter) -> Bool {
        Date() >= letter.openAt
    }
    
    func dateString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy.MM.dd (E) HH:mm"
        return f.string(from: date)
    }
    
    func remainingString(to date: Date) -> String {
        let now = Date()
        if date <= now {
            return "오늘 열 수 있어요"
        }
        
        let diff = Calendar.current.dateComponents([.day, .hour], from: now, to: date)
        let d = diff.day ?? 0
        let h = diff.hour ?? 0
        
        if d > 0 {
            return "D-\(d)  (\(d)일 \(h)시간 남음)"
        } else {
            return "\(h)시간 남음"
        }
    }
    
    private func sortLetters() {
        letters.sort {
            if $0.isFavorite == $1.isFavorite {
                return $0.openAt < $1.openAt
            }
            return $0.isFavorite && !$1.isFavorite
        }
    }
    
    private func saveLetters() {
        do {
            let data = try JSONEncoder().encode(letters)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            print("편지 저장 실패:", error)
        }
    }
    
    private func loadLetters() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        do {
            let decoded = try JSONDecoder().decode([FutureLetter].self, from: data)
            self.letters = decoded
            sortLetters()
        } catch {
            print("편지 로드 실패:", error)
        }
    }
}

// MARK: - 메인 뷰

struct ContentView: View {
    @StateObject private var vm = FutureDiaryViewModel()
    @State private var showCompose = false
    @State private var selectedLetter: FutureLetter?   // 미리보기 이동
    
    enum LetterTab {
        case open, waiting, favorite
    }
    @State private var selectedTab: LetterTab = .open
    
    var body: some View {
        TabView(selection: $selectedTab) {
            
            // 🔓 오픈 가능한 편지
            NavigationStack {
                letterListView(filter: .open)
                    .navigationTitle("Someday Diary")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        toolbarLeading
                        toolbarTrailing
                    }
            }
            .tabItem { Label("open", systemImage: "envelope.open") }
            .tag(LetterTab.open)
            
            // 🔒 기다리는 편지
            NavigationStack {
                letterListView(filter: .waiting)
                    .navigationTitle("Someday Diary")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        toolbarLeading
                        toolbarTrailing
                    }
            }
            .tabItem { Label("waiting", systemImage: "lock") }
            .tag(LetterTab.waiting)
            
            // ⭐ 즐겨찾기
            NavigationStack {
                letterListView(filter: .favorite)
                    .navigationTitle("Favorites")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        toolbarLeading
                        toolbarTrailing
                    }
            }
            .tabItem { Label("favorite", systemImage: "heart") }
            .tag(LetterTab.favorite)
        }
        .tint(.appNavy)
        .sheet(isPresented: $showCompose) {
            ComposeView(vm: vm)
        }
        .sheet(item: $selectedLetter) { letter in
            LetterPreviewView(vm: vm, letter: letter)
        }
        .onAppear {
            NotificationManager.shared.requestPermission()
        }
    }
    
    // MARK: - 툴바 버튼들
    
    private var toolbarLeading: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            if !vm.letters.isEmpty {
                EditButton()
                    .foregroundColor(.appNavy)
            }
        }
    }
    
    // MARK: - 툴바 오른쪽 (편지 작성 버튼)

    private var toolbarTrailing: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                showCompose = true
            } label: {
                // 👉 아이콘 + 동그라미를 한 번에 정리
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 18, weight: .semibold)) // 아이콘 크기
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)               // 동그라미 안에 딱 맞게
                    .background(
                        Circle()
                            .fill(Color.appNavy)                 // 네이비 동그라미
                    )
            }
            .buttonStyle(.plain)  // 네이게이션바 기본 스타일이랑 잘 섞이게
        }
    }

    
    // MARK: - 리스트 뷰 + 요약 카드
    
    private func letterListView(filter: LetterTab) -> some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            
            let openLetters     = vm.letters.filter { vm.canOpen($0) }
            let waitingLetters  = vm.letters.filter { !vm.canOpen($0) }
            let favoriteLetters = vm.letters.filter { $0.isFavorite }
            
            let target: [FutureLetter] = {
                switch filter {
                case .open:     return openLetters
                case .waiting:  return waitingLetters
                case .favorite: return favoriteLetters
                }
            }()
            
            if vm.letters.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "envelope.open")
                        .font(.system(size: 60))
                        .foregroundColor(.appNavy)
                    Text("아직 미래의 편지가 없어요")
                        .font(.headline)
                        .foregroundColor(.appNavy)
                    Text("오늘의 내가 미래의 나에게 편지를 보내볼까?")
                        .font(.subheadline)
                        .foregroundColor(.appNavy.opacity(0.6))
                }
                .multilineTextAlignment(.center)
                .padding()
            } else {
                List {
                    // 탭별 요약 카드
                    summaryCard(
                        filter: filter,
                        open: openLetters,
                        waiting: waitingLetters,
                        favorite: favoriteLetters
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    
                    if target.isEmpty {
                        VStack(spacing: 8) {
                            switch filter {
                            case .open:
                                Text("지금 바로 열 수 있는 편지가 없어요")
                                    .font(.subheadline)
                                    .foregroundColor(.appNavy.opacity(0.75))
                                Text("조금만 더 기다리면 도착할지도 몰라요.")
                                    .font(.caption)
                                    .foregroundColor(.appNavy.opacity(0.5))
                            case .waiting:
                                Text("기다리는 편지가 아직 없어요")
                                    .font(.subheadline)
                                    .foregroundColor(.appNavy.opacity(0.75))
                                Text("미래의 나에게 첫 번째 편지를 보내볼까?")
                                    .font(.caption)
                                    .foregroundColor(.appNavy.opacity(0.5))
                            case .favorite:
                                Text("즐겨찾기한 편지가 없어요")
                                    .font(.subheadline)
                                    .foregroundColor(.appNavy.opacity(0.75))
                                Text("마음에 드는 편지에 ⭐를 눌러보세요.")
                                    .font(.caption)
                                    .foregroundColor(.appNavy.opacity(0.5))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 32)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(target) { letter in
                            letterRow(letter, locked: !vm.canOpen(letter))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { target[$0].id }
                            vm.deleteLetters(ids: Set(ids))
                        }
                    }
                }
                .listStyle(.plain)
                .background(Color.appBackground)
            }
        }
    }
    
    // MARK: - 요약 카드
    
    private func summaryCard(
        filter: LetterTab,
        open: [FutureLetter],
        waiting: [FutureLetter],
        favorite: [FutureLetter]
    ) -> some View {
        
        // 탭마다 다른 타이틀 / 설명 / 하이라이트
        let titleText: String
        let descriptionText: String
        var highlightOpen = false
        var highlightWaiting = false
        var highlightFavorite = false
        
        switch filter {
        case .open:
            titleText = "오늘 바로 열 수 있는 편지"
            descriptionText = "지금 읽을 수 있는 편지를 먼저 확인해 보세요."
            highlightOpen = true
        case .waiting:
            titleText = "기다리고 있는 편지들"
            descriptionText = "언젠가 열릴 편지들의 타임라인이에요."
            highlightWaiting = true
        case .favorite:
            titleText = "내가 별표한 편지"
            descriptionText = "자주 꺼내보고 싶은 편지들을 모아두었어요."
            highlightFavorite = true
        }
        
        // 가장 가까운 D-day (waiting 기준)
        let nextLetter = waiting.sorted { $0.openAt < $1.openAt }.first
        
        return VStack(alignment: .leading, spacing: 8) {
            // 상단 타이틀/설명
            Text(titleText)
                .font(.headline)
                .foregroundColor(.appNavy)
            
            Text(descriptionText)
                .font(.caption)
                .foregroundColor(.appNavy.opacity(0.6))
            
            // 가운데 칩들
            HStack(spacing: 8) {
                countChip(
                    label: "open",
                    count: open.count,
                    isHighlighted: highlightOpen
                )
                countChip(
                    label: "waiting",
                    count: waiting.count,
                    isHighlighted: highlightWaiting
                )
                countChip(
                    label: "favorite",
                    count: favorite.count,
                    isHighlighted: highlightFavorite
                )
                Spacer()
            }
            .padding(.top, 4)
            
            // waiting 탭일 때만 D-day 강조
            if filter == .waiting, let letter = nextLetter {
                VStack(alignment: .leading, spacing: 2) {
                    Text("다음 편지 도착 예정")
                        .font(.caption)
                        .foregroundColor(.appNavy.opacity(0.7))
                    
                    Text(vm.dateString(letter.openAt))
                        .font(.subheadline)
                        .foregroundColor(.appNavy)
                    
                    Text(vm.remainingString(to: letter.openAt))
                        .font(.caption2)
                        .foregroundColor(.appNavy.opacity(0.6))
                }
                .padding(.top, 6)
            }
        }
        // ✅ 카드 배경/그림자 없이 평평하게
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }

    // MARK: - 요약칩 (open / waiting / favorite 개수 표시)

    private func countChip(
        label: String,
        count: Int,
        isHighlighted: Bool
    ) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption2)
            Text("\(count)")
                .font(.caption2.bold())
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 10)
        .background(
            Capsule()
                .fill(
                    isHighlighted
                    ? Color.appNavy.opacity(0.16)   // 선택된 탭 쪽만 살짝 더 진하게
                    : Color.appNavy.opacity(0.06)
                )
        )
        .foregroundColor(
            isHighlighted
            ? .appNavy
            : .appNavy.opacity(0.7)
        )
    }

    
    // MARK: - 편지 카드
    
    private func letterRow(_ letter: FutureLetter, locked: Bool) -> some View {
        Button {
            guard !locked else { return }
            selectedLetter = letter        // 봉투 미리보기 sheet 열기
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: locked ? "lock.circle" : "envelope.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(locked ? .gray.opacity(0.6) : .appNavy)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(letter.title)
                        .font(.headline)
                        .foregroundColor(.appNavy)
                        .lineLimit(1)
                    
                    if locked {
                        Text("\(vm.dateString(letter.openAt)) 에 열 수 있어요")
                            .font(.caption)
                            .foregroundColor(.appNavy.opacity(0.6))
                        
                        Text(vm.remainingString(to: letter.openAt))
                            .font(.caption2)
                            .foregroundColor(.appNavy.opacity(0.45))
                    } else {
                        Text("\(vm.dateString(letter.openAt)) 에 도착한 편지")
                            .font(.caption)
                            .foregroundColor(.appNavy.opacity(0.6))
                    }
                    
                    Text(letter.content)
                        .font(.subheadline)
                        .foregroundColor(.appNavy.opacity(0.7))
                        .lineLimit(2)
                }
                
                Spacer()
                
                Button {
                    vm.toggleFavorite(for: letter)
                } label: {
                    Image(systemName: letter.isFavorite ? "heart.fill" : "heart")
                        .foregroundColor(letter.isFavorite ? .red : .appNavy.opacity(0.5))
                        .font(.system(size: 20))
                        .padding(.leading, 4)
                }
                .buttonStyle(.plain)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.04),
                            radius: 10, x: 0, y: 4)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 편지 작성 화면

struct ComposeView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var vm: FutureDiaryViewModel
    
    @State private var title: String = ""
    @State private var content: String = ""
    @State private var openAt: Date = Date()
    
    private var canSend: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // 카드 1: 제목 + 날짜
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Title")
                                .font(.subheadline)
                                .foregroundColor(.appNavy.opacity(0.8))
                            
                            TextField("나에게 하고 싶은 말", text: $title)
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.appNavy)
                                .padding(.vertical, 6)
                            
                            Divider()
                                .background(Color.appNavy.opacity(0.15))
                            
                            Text("✉️ When should I open the letter?")
                                .font(.subheadline)
                                .foregroundColor(.appNavy.opacity(0.8))
                            
                            DatePicker(
                                "",
                                selection: $openAt,
                                in: Date()...,
                                displayedComponents: [.date, .hourAndMinute]
                            )
                            .labelsHidden()
                            .accentColor(.appNavy)
                        }
                        .padding(18)
                        .background(
                            RoundedRectangle(cornerRadius: 18)
                                .fill(Color.white)
                                .shadow(color: .black.opacity(0.04),
                                        radius: 10, x: 0, y: 4)
                        )
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        
                        // 카드 2: 내용
                        VStack(alignment: .leading, spacing: 10) {
                            Text("언젠간 열어 볼 무언가")
                                .font(.subheadline)
                                .foregroundColor(.appNavy.opacity(0.8))
                            
                            ZStack(alignment: .topLeading) {
                                if content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text("나에게 하고 싶은 말")
                                        .font(.body)
                                        .foregroundColor(.appNavy.opacity(0.3))
                                        .padding(.top, 8)
                                        .padding(.horizontal, 4)
                                }
                                
                                TextEditor(text: $content)
                                    .frame(minHeight: 220)
                                    .font(.body)
                                    .foregroundColor(.appNavy)
                                    .scrollContentBackground(.hidden)
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color.appNavy.opacity(0.12), lineWidth: 1)
                            )
                        }
                        .padding(18)
                        .background(
                            RoundedRectangle(cornerRadius: 18)
                                .fill(Color.white)
                                .shadow(color: .black.opacity(0.04),
                                        radius: 10, x: 0, y: 4)
                        )
                        .padding(.horizontal, 16)
                        
                        Spacer(minLength: 20)
                    }
                    .padding(.bottom, 20)
                    .onTapGesture { hideKeyboard() }
                }
            }
            .navigationTitle("Someday Diary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close") {
                        dismiss()
                    }
                    .foregroundColor(.appNavy)
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("send") {
                        if canSend {
                            vm.addLetter(title: title, content: content, openAt: openAt)
                            dismiss()
                        }
                    }
                    .foregroundColor(canSend ? .appNavy : .appNavy.opacity(0.3))
                    .disabled(!canSend)
                }
            }
        }
    }
}

// MARK: - 봉투 미리보기 화면 (슬라이드해서 열기)

struct LetterPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var vm: FutureDiaryViewModel
    let letter: FutureLetter
    
    @State private var dragOffset: CGFloat = 0
    @State private var showDetail = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground
                    .ignoresSafeArea()
                
                Circle()
                    .fill(Color.white.opacity(0.4))
                    .frame(width: 180, height: 180)
                    .offset(x: -140, y: -260)
                
                Circle()
                    .fill(Color.white.opacity(0.35))
                    .frame(width: 220, height: 220)
                    .offset(x: 130, y: 220)
                
                VStack(spacing: 28) {
                    Spacer(minLength: 40)
                    
                    VStack(spacing: 6) {
                        Text("너를 위한 편지가 기다리고 있어요")
                            .font(.subheadline)
                            .foregroundColor(.appNavy.opacity(0.85))
                        
                        Text("과거의 내가 오늘의 너에게 남겨둔 한 장의 기록")
                            .font(.caption)
                            .foregroundColor(.appNavy.opacity(0.5))
                    }
                    
                    ZStack {
                        RoundedRectangle(cornerRadius: 26)
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.08),
                                    radius: 16, x: 0, y: 10)
                        
                        VStack(spacing: 16) {
                            HStack {
                                Text("그때의 기억")
                                    .font(.caption2)
                                    .foregroundColor(.appNavy.opacity(0.7))
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 10)
                                    .background(
                                        Capsule()
                                            .fill(Color.appNavy.opacity(0.06))
                                    )
                                
                                Spacer()
                                
                                Image(systemName: "sparkles")
                                    .font(.system(size: 16))
                                    .foregroundColor(.yellow.opacity(0.9))
                            }
                            
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "envelope.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(.appNavy)
                                
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(letter.title)
                                        .font(.headline)
                                        .foregroundColor(.appNavy)
                                        .lineLimit(2)
                                    
                                    Text("보낸 사람 : ")
                                        .font(.caption)
                                        .foregroundColor(.appNavy.opacity(0.6))
                                }
                                
                                Spacer()
                            }
                            .padding(.top, 4)
                            
                            Divider()
                                .background(Color.appNavy.opacity(0.12))
                                .padding(.vertical, 4)
                            
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("작성일")
                                        .font(.caption2)
                                        .foregroundColor(.appNavy.opacity(0.6))
                                    Text(vm.dateString(letter.createdAt))
                                        .font(.caption)
                                        .foregroundColor(.appNavy.opacity(0.9))
                                }
                                
                                Spacer()
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("열 수 있는 시간")
                                        .font(.caption2)
                                        .foregroundColor(.appNavy.opacity(0.6))
                                    Text(vm.dateString(letter.openAt))
                                        .font(.caption)
                                        .foregroundColor(.appNavy.opacity(0.9))
                                }
                            }
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("살짝 미리 보기")
                                    .font(.caption2)
                                    .foregroundColor(.appNavy.opacity(0.6))
                                
                                Text(letter.content)
                                    .font(.caption)
                                    .foregroundColor(.appNavy.opacity(0.6))
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 2)
                        }
                        .padding(22)
                    }
                    .frame(height: 250)
                    .padding(.horizontal, 28)
                    .offset(x: dragOffset)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                let translation = value.translation.width
                                dragOffset = max(0, translation)
                            }
                            .onEnded { value in
                                let translation = value.translation.width
                                if translation > 120 {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        dragOffset = 400
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                        showDetail = true
                                    }
                                } else {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        dragOffset = 0
                                    }
                                }
                            }
                    )
                    
                    swipeHintBar
                    
                    Spacer()
                }
            }
            .navigationTitle("Diary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") {
                        dismiss()
                    }
                    .foregroundColor(.appNavy)
                }
            }
            .navigationDestination(isPresented: $showDetail) {
                LetterDetailView(vm: vm, letter: letter)
            }
        }
        .onAppear {
            dragOffset = 0
            showDetail = false
        }
    }
    
    private var swipeHintBar: some View {
        let clamped = min(max(dragOffset, 0), 180)
        let progress = clamped / 180
        
        return VStack(spacing: 8) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.appNavy.opacity(0.08))
                    .frame(height: 36)
                
                Capsule()
                    .fill(Color.appNavy.opacity(0.18))
                    .frame(width: 60 + (120 * progress), height: 36)
                
                HStack {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                    Text("오른쪽으로 밀어서 열어보기")
                        .font(.caption)
                }
                .foregroundColor(.appNavy.opacity(0.8))
                .padding(.horizontal, 14)
            }
            .padding(.horizontal, 60)
            
            Text("살짝 오른쪽으로 밀어 편지를 열어줘")
                .font(.caption2)
                .foregroundColor(.appNavy.opacity(0.55))
        }
        .animation(.easeOut(duration: 0.18), value: dragOffset)
    }
}

// MARK: - 편지 상세 화면

struct LetterDetailView: View {
    @ObservedObject var vm: FutureDiaryViewModel
    let letter: FutureLetter
    
    @State private var showContent = false
    
    var body: some View {
        ZStack {
            Color.appBackground
                .ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            Image(systemName: "envelope.open.fill")
                                .font(.system(size: 30))
                                .foregroundColor(.appNavy)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("과거의 나에게서 온 편지")
                                    .font(.caption)
                                    .foregroundColor(.appNavy.opacity(0.6))
                                
                                Text(letter.title)
                                    .font(.title3.weight(.semibold))
                                    .foregroundColor(.appNavy)
                                    .multilineTextAlignment(.leading)
                            }
                            
                            Spacer()
                        }
                        
                        Divider()
                            .background(Color.appNavy.opacity(0.12))
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Text("작성일")
                                .font(.caption)
                                .foregroundColor(.appNavy.opacity(0.6))
                            Text(vm.dateString(letter.createdAt))
                                .font(.subheadline)
                                .foregroundColor(.appNavy)
                            
                            Text("💌 편지를 처음 열어본 날")
                                .font(.caption)
                                .foregroundColor(.appNavy.opacity(0.6))
                                .padding(.top, 6)
                            Text(vm.dateString(letter.openAt))
                                .font(.subheadline)
                                .foregroundColor(.appNavy)
                        }
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.04),
                                    radius: 10, x: 0, y: 4)
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Letter to you")
                            .font(.subheadline)
                            .foregroundColor(.appNavy.opacity(0.8))
                        
                        Text(letter.content)
                            .font(.body)
                            .foregroundColor(.appNavy)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.04),
                                    radius: 10, x: 0, y: 4)
                    )
                    .padding(.horizontal, 16)
                    
                    Spacer(minLength: 20)
                }
                .scaleEffect(showContent ? 1.0 : 0.9)
                .opacity(showContent ? 1.0 : 0.0)
                .offset(y: showContent ? 0 : 20)
                .animation(
                    .spring(response: 0.4, dampingFraction: 0.85),
                    value: showContent
                )
                .padding(.bottom, 20)
            }
        }
        .navigationTitle("언젠가 열어볼 무언가")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            showContent = true
        }
        .onDisappear {
            showContent = false
        }
    }
}

// MARK: - 키보드 내리기

extension View {
    func hideKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
    }
}
