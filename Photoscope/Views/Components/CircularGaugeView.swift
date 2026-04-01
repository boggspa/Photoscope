//
//  CircularGaugeView.swift
//  Photoscope
//

import SwiftUI

/// FCP-style 360° circular gauge showing background task progress
struct CircularGaugeView: View {
    let progress: Double  // 0.0 to 1.0
    let activeTaskCount: Int
    let isAnimating: Bool
    let size: CGFloat

    @State private var rotation: Double = 0
    private let animationDuration = 2.0

    init(progress: Double, activeTaskCount: Int, isAnimating: Bool, size: CGFloat = 56) {
        self.progress = progress
        self.activeTaskCount = activeTaskCount
        self.isAnimating = isAnimating
        self.size = size
    }

    var body: some View {
        ZStack {
            // Background circle
            Circle()
                .fill(Color(.controlBackgroundColor))
                .frame(width: size, height: size)

            // Progress ring (outer arc)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    progressColor,
                    style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round)
                )
                .frame(width: size - 4, height: size - 4)
                .rotationEffect(.degrees(-90))  // Start from top
                .animation(.linear(duration: 0.3), value: progress)

            // Rotating dash animation when tasks active
            if isAnimating {
                Circle()
                    .trim(from: 0, to: 0.1)
                    .stroke(
                        progressColor,
                        style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round, dash: [2, 4])
                    )
                    .frame(width: size - 4, height: size - 4)
                    .rotationEffect(.degrees(rotation))
                    .onAppear {
                        withAnimation(.linear(duration: animationDuration).repeatForever(autoreverses: false)) {
                            rotation = 360
                        }
                    }
            }

            // Center badge with task count
            VStack(spacing: 1) {
                Image(systemName: taskIcon)
                    .font(.system(size: size * 0.22, weight: .semibold))
                Text("\(activeTaskCount)")
                    .font(.system(size: size * 0.19, weight: .semibold).monospacedDigit())
            }
            .foregroundStyle(badgeColor)
            .opacity(activeTaskCount > 0 ? 1.0 : 0.5)
        }
        .frame(width: size, height: size)
    }

    // MARK: - Styling

    private var progressColor: Color {
        if activeTaskCount == 0 {
            return Color.gray.opacity(0.3)
        } else if progress >= 0.95 {
            return Color.green
        } else {
            return Color.accentColor
        }
    }

    private var badgeColor: Color {
        if activeTaskCount == 0 {
            return Color.gray
        } else if progress >= 0.95 {
            return Color.green
        } else {
            return Color.accentColor
        }
    }

    private var taskIcon: String {
        if activeTaskCount == 0 {
            return "checkmark.circle.fill"
        } else if activeTaskCount == 1 {
            return "hourglass"
        } else {
            return "hourglass.tophalf.filled"
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        Text("Compact (56px) - for header")
            .font(.caption).foregroundStyle(.secondary)
        HStack(spacing: 12) {
            CircularGaugeView(progress: 0.0, activeTaskCount: 0, isAnimating: false, size: 56)
            CircularGaugeView(progress: 0.3, activeTaskCount: 2, isAnimating: true, size: 56)
            CircularGaugeView(progress: 0.75, activeTaskCount: 3, isAnimating: true, size: 56)
            CircularGaugeView(progress: 1.0, activeTaskCount: 1, isAnimating: false, size: 56)
        }

        Text("Large (72px) - for dedicated row")
            .font(.caption).foregroundStyle(.secondary)
        HStack(spacing: 20) {
            CircularGaugeView(progress: 0.95, activeTaskCount: 5, isAnimating: true, size: 72)
            CircularGaugeView(progress: 1.0, activeTaskCount: 0, isAnimating: false, size: 72)
        }
    }
    .padding()
}
