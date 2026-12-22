import SwiftUI

/// 画面预览：点一下 = 车机对应坐标点按，拖动 = 滑动
struct StreamView: View {
    @EnvironmentObject var client: CarClient
    @ObservedObject var stream: MjpegStream

    var body: some View {
        GeometryReader { geo in
            let box = geo.size
            let ss = client.screenSize
            let rect = fitRect(inner: ss, in: box)
            ZStack {
                Color.black
                if let img = stream.image {
                    Image(uiImage: img)
                        .resizable()
                        .interpolation(.low)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: box.width, height: box.height)
                        .allowsHitTesting(false)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "rectangle.on.rectangle.slash")
                            .font(.system(size: 30))
                        Text(stream.message.isEmpty ? "无画面" : stream.message)
                            .font(.footnote)
                    }
                    .foregroundColor(.gray)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { g in
                        let from = map(g.startLocation, rect: rect, screen: ss)
                        let to = map(g.location, rect: rect, screen: ss)
                        let moved = hypot(g.translation.width, g.translation.height)
                        if moved < 12 {
                            if let p = from {
                                client.tap(x: p.x, y: p.y)
                            }
                        } else if let a = from, let b = to {
                            client.swipe(from: a, to: b)
                        }
                    }
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
    }

    private func fitRect(inner: CGSize, in box: CGSize) -> CGRect {
        guard inner.width > 0, inner.height > 0 else { return CGRect(origin: .zero, size: box) }
        let ratio = inner.width / inner.height
        var w = box.width
        var h = w / ratio
        if h > box.height {
            h = box.height
            w = h * ratio
        }
        return CGRect(x: (box.width - w) / 2, y: (box.height - h) / 2, width: w, height: h)
    }

    private func map(_ p: CGPoint, rect: CGRect, screen: CGSize) -> CGPoint? {
        guard rect.width > 0, rect.height > 0 else { return nil }
        guard rect.contains(p) else { return nil }
        let x = (p.x - rect.minX) / rect.width * screen.width
        let y = (p.y - rect.minY) / rect.height * screen.height
        return CGPoint(x: max(0, min(screen.width - 1, x)),
                       y: max(0, min(screen.height - 1, y)))
    }
}
