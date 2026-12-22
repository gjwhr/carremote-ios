import Foundation
import UIKit

/// 解析车机推来的 MJPEG 流（multipart/x-mixed-replace）
final class MjpegStream: NSObject, ObservableObject {
    @Published var image: UIImage?
    @Published var running = false
    @Published var message: String = "无画面"

    private var session: URLSession!
    private var task: URLSessionDataTask?
    private var buffer = Data()
    private var currentURL: URL?

    override init() {
        super.init()
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 0
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: OperationQueue())
    }

    func start(_ url: URL?) {
        guard let url = url else {
            message = "地址无效"
            return
        }
        if running && currentURL == url { return }
        stop()
        currentURL = url
        buffer.removeAll(keepingCapacity: true)
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        task = session.dataTask(with: req)
        task?.resume()
        running = true
        message = "连接画面中…"
    }

    func stop() {
        task?.cancel()
        task = nil
        running = false
        currentURL = nil
    }
}

extension MjpegStream: URLSessionDataDelegate {
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        buffer.append(data)
        drain()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        DispatchQueue.main.async {
            self.running = false
            if self.image == nil {
                self.message = "画面已断开"
            }
        }
    }

    private func drain() {
        let soi = Data([0xFF, 0xD8])
        let eoi = Data([0xFF, 0xD9])
        while true {
            guard let head = buffer.range(of: soi) else { break }
            if head.lowerBound > buffer.startIndex {
                buffer.removeSubrange(buffer.startIndex..<head.lowerBound)
            }
            guard let tail = buffer.range(of: eoi), tail.lowerBound > buffer.startIndex else { break }
            let frame = buffer.subdata(in: buffer.startIndex..<tail.upperBound)
            buffer.removeSubrange(buffer.startIndex..<tail.upperBound)
            if let img = UIImage(data: frame) {
                DispatchQueue.main.async {
                    self.image = img
                    self.message = ""
                }
            }
        }
        if buffer.count > 3_000_000 {
            buffer.removeAll(keepingCapacity: true)
        }
    }
}
