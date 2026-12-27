import SwiftUI

struct SkeletonGrid: View {
    var columns: Int = 3
    var rows: Int = 4

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: LKSSpacing.gridColumn), count: columns)
    }

    var body: some View {
        LazyVGrid(columns: gridColumns, alignment: .leading, spacing: LKSSpacing.gridRow) {
            ForEach(0..<(columns * rows), id: \.self) { _ in
                VStack(alignment: .leading, spacing: 0) {
                    RoundedRectangle(cornerRadius: LKSRadius.cover, style: .continuous)
                        .fill(LKSColor.skeleton)
                        .aspectRatio(2.0 / 3.0, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(LKSColor.skeleton)
                        .frame(height: 15)
                        .padding(.top, LKSSpacing.sm)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(LKSColor.skeleton)
                        .frame(width: 64, height: 12)
                        .padding(.top, LKSSpacing.xs)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityLabel("正在加载")
    }
}
