import SwiftUI

struct SplashView: View {
    @Binding var isActive: Bool

    // 애니메이션 상태
    @State private var openEnvelope = false
    @State private var raisePaper = false
    @State private var spinHourglass = false

    // 크기 상수 (실사용 느낌으로 고정)
    private let envSize: CGFloat = 88
    private let paperW: CGFloat = 76
    private let paperH: CGFloat = 92

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            VStack {
                Spacer()

                HStack(spacing: 16) {

                    // MARK: - 봉투 + 편지지
                    ZStack {
                        // 📄 편지지 — 봉투 뒤에 깔고, 아래에서 위로 "쭉"
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(.white)
                            .frame(width: paperW, height: paperH)
                            .overlay(
                                VStack(spacing: 7) {
                                    Capsule().fill(Color.appNavy.opacity(0.12)).frame(height: 6)
                                    Capsule().fill(Color.appNavy.opacity(0.10)).frame(height: 6)
                                    Capsule().fill(Color.appNavy.opacity(0.08)).frame(height: 6)
                                }
                                .padding(.horizontal, 10)
                                .padding(.top, 12),
                                alignment: .top
                            )
                            // ✅ 처음엔 봉투 아래쪽에 "꽂혀서" 완전히 가려짐
                            .offset(y: raisePaper ? -56 : 32)
                            .opacity(raisePaper ? 1 : 0)
                            .scaleEffect(raisePaper ? 1.0 : 0.98)
                            .shadow(color: .black.opacity(raisePaper ? 0.12 : 0),
                                    radius: 8, x: 0, y: 6)
                            .animation(.spring(response: 0.6, dampingFraction: 0.86), value: raisePaper)
                            .zIndex(0)

                        // ✉️ 닫힌 봉투 → 열린 봉투로 자연스럽게 교체
                        Image(systemName: "envelope.fill")
                            .font(.system(size: envSize))
                            .foregroundColor(.appNavy)
                            .opacity(openEnvelope ? 0 : 1)
                            .scaleEffect(openEnvelope ? 0.98 : 1.0)
                            .animation(.easeOut(duration: 0.25), value: openEnvelope)
                            .zIndex(1)

                        Image(systemName: "envelope.open.fill")
                            .font(.system(size: envSize))
                            .foregroundColor(.appNavy)
                            .opacity(openEnvelope ? 1 : 0)
                            .scaleEffect(openEnvelope ? 1.0 : 1.02)
                            .animation(.easeOut(duration: 0.35), value: openEnvelope)
                            .zIndex(2)

                        // ❤️ 하트
                        Image(systemName: "heart.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.red)
                            .offset(x: 30, y: -28)
                            .opacity(openEnvelope ? 1 : 0)
                            .scaleEffect(openEnvelope ? 1.0 : 0.6)
                            .animation(.easeOut(duration: 0.35), value: openEnvelope)
                            .zIndex(3)
                    }
                    .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 8)

                    // MARK: - 모래시계 (편지 옆에서 회전)
                    Image(systemName: "hourglass")
                        .font(.system(size: 34))
                        .foregroundColor(.appNavy.opacity(0.9))
                        .rotationEffect(.degrees(spinHourglass ? 360 : 0))
                        .animation(
                            .linear(duration: 1.5).repeatForever(autoreverses: false),
                            value: spinHourglass
                        )
                }

                // MARK: - 텍스트
                VStack(spacing: 8) {
                    Text("Someday Diary")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(.appNavy)

                    Text("기다림 속에 남겨 둔 나의 기록")
                        .font(.subheadline)
                        .foregroundColor(.appNavy.opacity(0.55))
                }
                .padding(.top, 18)

                Spacer()
            }
        }
        .onAppear {
            openEnvelope = false
            raisePaper = false
            spinHourglass = true

            // 1) 봉투가 먼저 "열리는 느낌"으로 바뀌고
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                openEnvelope = true
            }

            // 2) 그 직후 편지지가 봉투 안에서 자연스럽게 올라옴
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                raisePaper = true
            }

            // 3) 화면 전환
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                withAnimation(.easeOut(duration: 0.3)) {
                    isActive = false
                }
            }
        }
    }
}

