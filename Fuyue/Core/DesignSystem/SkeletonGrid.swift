import SwiftUI

struct SkeletonGrid: View {
    var columns: Int = 3
    var rows: Int = 4

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: FuyueSpacing.gridColumn), count: columns)
    }

    var body: some View {
        LazyVGrid(columns: gridColumns, alignment: .leading, spacing: FuyueSpacing.gridRow) {
            ForEach(0..<(columns * rows), id: \.self) { _ in
                VStack(alignment: .leading, spacing: 0) {
                    RoundedRectangle(cornerRadius: FuyueRadius.cover, style: .continuous)
                        .fill(FuyueColor.skeleton)
                        .aspectRatio(2.0 / 3.0, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(FuyueColor.skeleton)
                        .frame(height: 15)
                        .padding(.top, FuyueSpacing.sm)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(FuyueColor.skeleton)
                        .frame(width: 64, height: 12)
                        .padding(.top, FuyueSpacing.xs)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityLabel("正在加载")
    }
}
