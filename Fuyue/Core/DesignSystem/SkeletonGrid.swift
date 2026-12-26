import SwiftUI

struct SkeletonGrid: View {
    var columns: Int = 2
    var rows: Int = 3

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 16), count: columns)
    }

    var body: some View {
        LazyVGrid(columns: gridColumns, alignment: .leading, spacing: 24) {
            ForEach(0..<(columns * rows), id: \.self) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(FuyueColor.skeleton)
                        .aspectRatio(2.0 / 3.0, contentMode: .fit)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(FuyueColor.skeleton)
                        .frame(height: 16)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(FuyueColor.skeleton)
                        .frame(width: 80, height: 12)
                }
            }
        }
        .accessibilityLabel("正在加载")
    }
}
