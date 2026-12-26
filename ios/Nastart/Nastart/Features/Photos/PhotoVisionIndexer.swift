import Foundation
import CoreGraphics
import ImageIO
import Vision

struct PhotoDetectedFace: Sendable {
    let boundingBox: PhotoNormalizedRect
    let featureVector: [Float]
}

struct PhotoVisionAnalysisResult: Sendable {
    let ocrText: String
    let sceneLabels: [String]
    let faces: [PhotoDetectedFace]
    let takenAt: Date?
}

enum PhotoVisionIndexer {
    private static let sceneAliases: [String: String] = [
        // Animals & Pets
        "dog": "狗",
        "puppy": "狗",
        "canine": "狗",
        "adult dog": "狗",
        "cat": "猫",
        "kitten": "猫",
        "feline": "猫",
        "adult cat": "猫",
        "pet": "宠物",
        "animal": "动物",
        "mammal": "动物",
        "bird": "鸟",
        "fish": "鱼",
        // People
        "person": "人物",
        "people": "人物",
        "adult": "人物",
        "human": "人物",
        "crowd": "人群",
        "portrait": "人像",
        "selfie": "自拍",
        "child": "儿童",
        "kid": "儿童",
        "baby": "宝宝",
        "infant": "宝宝",
        // Documents, Text & Screens
        "document": "文档",
        "paper": "文档",
        "page": "文档",
        "screenshot": "截图",
        "screen": "屏幕",
        "text": "文字",
        "handwriting": "手写文字",
        "receipt": "票据",
        "invoice": "票据",
        "ticket": "票券",
        "book": "书籍",
        "chart": "图表",
        "graph": "图表",
        "diagram": "图表",
        "map": "地图",
        "sign": "标识",
        "poster": "海报",
        "menu": "菜单",
        "qr code": "二维码",
        "barcode": "条码",
        // Food, Drink & Tableware
        "food": "食物",
        "meal": "餐饮",
        "dish": "美食",
        "cuisine": "美食",
        "noodle": "面食",
        "noodles": "面食",
        "rice": "米饭",
        "bread": "面包",
        "cake": "甜点",
        "dessert": "甜点",
        "snack": "零食",
        "fruit": "水果",
        "vegetable": "蔬菜",
        "meat": "肉类",
        "seafood": "海鲜",
        "drink": "饮品",
        "beverage": "饮品",
        "coffee": "咖啡",
        "tea": "茶饮",
        "bottle": "瓶装饮品",
        "wine": "酒水",
        "beer": "酒水",
        "tableware": "餐具",
        "utensil": "餐具",
        "cutlery": "餐具",
        "bowl": "餐具",
        "plate": "餐具",
        "cup": "杯具",
        "glass": "杯具",
        "mug": "杯具",
        // Clothing & Fashion
        "clothing": "服饰",
        "apparel": "服饰",
        "shirt": "服饰",
        "jacket": "服饰",
        "coat": "服饰",
        "dress": "服饰",
        "pants": "服饰",
        "shoe": "鞋履",
        "shoes": "鞋履",
        "bag": "箱包",
        "handbag": "箱包",
        "backpack": "箱包",
        "glasses": "眼镜",
        "sunglasses": "眼镜",
        "watch": "手表",
        "jewelry": "饰品",
        "textile": "织物",
        "fabric": "织物",
        // Home, Furniture & Electronics
        "indoor": "室内",
        "room": "房间",
        "living room": "客厅",
        "bedroom": "卧室",
        "kitchen": "厨房",
        "bathroom": "浴室",
        "office": "办公",
        "furniture": "家具",
        "chair": "家具",
        "sofa": "沙发",
        "couch": "沙发",
        "table": "桌面",
        "desk": "书桌",
        "bed": "床品",
        "cabinet": "柜子",
        "shelf": "置物架",
        "window": "窗户",
        "door": "门",
        "lamp": "灯具",
        "light": "灯光",
        "lighting": "灯光",
        "wood": "木制品",
        "wood product": "木制品",
        "machine": "设备",
        "appliance": "家电",
        "home appliance": "家电",
        "consumer electronics": "电子设备",
        "electronics": "电子设备",
        "electronic": "电子设备",
        "computer": "电脑",
        "laptop": "电脑",
        "monitor": "显示器",
        "keyboard": "键盘",
        "phone": "手机",
        "smartphone": "手机",
        "mobile phone": "手机",
        "camera": "相机",
        "television": "电视",
        "tv": "电视",
        // Nature & Outdoors
        "outdoor": "户外",
        "nature": "自然风光",
        "landscape": "风景",
        "scenery": "风景",
        "beach": "海滩",
        "ocean": "海洋",
        "sea": "海洋",
        "mountain": "山景",
        "hill": "山景",
        "forest": "森林",
        "woods": "森林",
        "tree": "树木",
        "flower": "花卉",
        "blossom": "花卉",
        "plant": "植物",
        "grass": "草地",
        "park": "公园",
        "garden": "花园",
        "sky": "天空",
        "cloud": "云朵",
        "sunset": "日落",
        "sunrise": "日出",
        "night": "夜景",
        "night sky": "夜景",
        "snow": "雪景",
        "rain": "雨景",
        "water": "水景",
        "lake": "湖泊",
        "river": "河流",
        // Transport & City
        "car": "汽车",
        "automobile": "汽车",
        "sedan": "汽车",
        "suv": "汽车",
        "vehicle": "车辆",
        "truck": "车辆",
        "bus": "公交",
        "motorcycle": "摩托",
        "bicycle": "自行车",
        "airplane": "飞机",
        "aircraft": "飞机",
        "train": "火车",
        "subway": "地铁",
        "boat": "船只",
        "ship": "船只",
        "building": "建筑",
        "architecture": "建筑",
        "house": "建筑",
        "skyscraper": "城市建筑",
        "city": "城市",
        "urban": "城市",
        "street": "街道",
        "road": "道路",
        "highway": "道路",
        "bridge": "桥梁",
        // Lifestyle & Sports
        "sport": "运动",
        "sports": "运动",
        "fitness": "健身",
        "toy": "玩具",
        "game": "游戏",
        "art": "艺术",
        "painting": "绘画",
        "drawing": "绘画",
        "music": "音乐",
        "musical instrument": "乐器",
        "cosmetics": "美妆",
        "medicine": "药品",
        "package": "包装",
        "box": "包装"
    ]

    static func isChineseDisplayLanguage(defaults: UserDefaults = .standard) -> Bool {
        let raw = defaults.string(forKey: AppLanguage.storageKey)
        let language = raw.flatMap(AppLanguage.init(rawValue:)) ?? .system
        switch language {
        case .zhHans:
            return true
        case .en:
            return false
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? Locale.current.identifier.lowercased()
            return preferred.hasPrefix("zh")
        }
    }

    static func localizedDisplayLabels(
        from rawLabels: [String],
        isChinese: Bool = isChineseDisplayLanguage()
    ) -> [String] {
        var result: [String] = []
        var seen = Set<String>()

        if isChinese {
            for raw in rawLabels {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                if containsCJK(trimmed) {
                    if seen.insert(trimmed).inserted {
                        result.append(trimmed)
                    }
                    continue
                }
                let normalized = trimmed.replacingOccurrences(of: "_", with: " ").lowercased()
                if let exact = sceneAliases[normalized] {
                    if seen.insert(exact).inserted {
                        result.append(exact)
                    }
                    continue
                }
                for token in normalized.split(separator: " ").map(String.init) {
                    if let mapped = sceneAliases[token], seen.insert(mapped).inserted {
                        result.append(mapped)
                    }
                }
            }
        } else {
            for raw in rawLabels {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, !containsCJK(trimmed) else { continue }
                let normalized = trimmed.replacingOccurrences(of: "_", with: " ").lowercased()
                if seen.insert(normalized).inserted {
                    result.append(normalized)
                }
            }
        }

        return result
    }

    private static func containsCJK(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(scalar.value)
                || (0x3400...0x4DBF).contains(scalar.value)
        }
    }

    static func extractTakenDate(from data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] else {
            return nil
        }
        let raw = (exif[kCGImagePropertyExifDateTimeOriginal] as? String)
            ?? (exif[kCGImagePropertyExifDateTimeDigitized] as? String)
        guard let raw, !raw.isEmpty else { return nil }
        return Self.parseEXIFDate(raw)
    }

    private static let exifDateFormatterLock = NSLock()
    private static let exifDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter
    }()

    private static func parseEXIFDate(_ raw: String) -> Date? {
        exifDateFormatterLock.lock()
        defer { exifDateFormatterLock.unlock() }
        return exifDateFormatter.date(from: raw)
    }

    static func downsampleCGImage(from data: Data, maxPixelSize: Int = 1280) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func analyze(
        imageData: Data,
        includeFaces: Bool = true,
        maxPixelSize: Int = 640
    ) async throws -> PhotoVisionAnalysisResult {
        try await Task.detached(priority: .utility) {
            try Task.checkCancellation()
            let takenAt = extractTakenDate(from: imageData)
            guard let cgImage = downsampleCGImage(from: imageData, maxPixelSize: maxPixelSize) else {
                return PhotoVisionAnalysisResult(ocrText: "", sceneLabels: [], faces: [], takenAt: takenAt)
            }
            return try analyze(cgImage: cgImage, takenAt: takenAt, includeFaces: includeFaces)
        }.value
    }

    static func shouldSkipFaceDetection(forRawSceneConfidences confidences: [String: Float]) -> Bool {
        if (confidences["screenshot"] ?? 0) >= 0.40 {
            return true
        }
        let nonPhotoKeys = ["anime", "cartoon", "illustration", "drawing", "comics", "comic"]
        return nonPhotoKeys.contains { (confidences[$0] ?? 0) >= 0.25 }
    }

    static func prefersAccurateOCR(forRawSceneConfidences confidences: [String: Float]) -> Bool {
        let textHeavyKeys = [
            "document", "paper", "page", "screenshot", "screen", "text", "handwriting",
            "receipt", "invoice", "ticket", "book", "chart", "graph", "diagram",
            "map", "sign", "poster", "menu", "qr code", "barcode", "newspaper",
            "magazine", "whiteboard", "presentation", "computer", "monitor", "laptop",
            "phone", "smartphone"
        ]
        return textHeavyKeys.contains { (confidences[$0] ?? 0) >= 0.20 }
    }

    static func isAcceptableFaceBox(_ box: CGRect, captureQuality: Float?) -> Bool {
        guard box.width >= 0.045, box.height >= 0.045 else {
            return false
        }
        if let quality = captureQuality, quality < 0.28 {
            return false
        }
        return true
    }

    static func analyze(
        cgImage: CGImage,
        takenAt: Date? = nil,
        includeFaces: Bool = true
    ) throws -> PhotoVisionAnalysisResult {
        try Task.checkCancellation()

        let classifyRequest = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try? handler.perform([classifyRequest])

        // 1. Scene / object labels (run first so OCR & face detection can adapt)
        var labelSet: [String] = []
        var seenLabels = Set<String>()
        var rawConfidences: [String: Float] = [:]
        let topClassifications = (classifyRequest.results ?? [])
            .filter { $0.confidence >= 0.35 }
            .sorted { $0.confidence > $1.confidence }
            .prefix(8)

        for item in topClassifications {
            let cleaned = item.identifier.replacingOccurrences(of: "_", with: " ").lowercased()
            rawConfidences[cleaned] = max(rawConfidences[cleaned] ?? 0, item.confidence)
            if seenLabels.insert(cleaned).inserted {
                labelSet.append(cleaned)
            }
            for token in cleaned.split(separator: " ").map(String.init) {
                if let zh = sceneAliases[token], seenLabels.insert(zh).inserted {
                    labelSet.append(zh)
                }
            }
        }

        // 2. Adaptive OCR: use heavy .accurate only on text/document/screen scenes; .fast otherwise
        let useAccurateOCR = prefersAccurateOCR(forRawSceneConfidences: rawConfidences)
        let textRequest = VNRecognizeTextRequest()
        textRequest.recognitionLevel = useAccurateOCR ? .accurate : .fast
        textRequest.usesLanguageCorrection = useAccurateOCR
        textRequest.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
        try? handler.perform([textRequest])

        let ocrLines: [String] = (textRequest.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let ocrText = String(ocrLines.joined(separator: "\n").prefix(2000))

        // 3. Faces + compact feature embeddings (skip on screenshots/anime and filter low-quality/tiny faces)
        var detectedFaces: [PhotoDetectedFace] = []
        if includeFaces && !shouldSkipFaceDetection(forRawSceneConfidences: rawConfidences) {
            let qualityRequest = VNDetectFaceCaptureQualityRequest()
            var faceObservations: [VNFaceObservation] = []
            if (try? handler.perform([qualityRequest])) != nil,
               let results = qualityRequest.results, !results.isEmpty {
                faceObservations = Array(results.prefix(12))
            } else {
                let faceRequest = VNDetectFaceRectanglesRequest()
                try? handler.perform([faceRequest])
                faceObservations = Array((faceRequest.results ?? []).prefix(12))
            }

            for face in faceObservations {
                guard isAcceptableFaceBox(face.boundingBox, captureQuality: face.faceCaptureQuality) else {
                    continue
                }
                let box = PhotoNormalizedRect(cgRect: face.boundingBox)
                let vector = extractFaceVector(from: cgImage, normalizedBox: face.boundingBox)
                if !vector.isEmpty {
                    detectedFaces.append(PhotoDetectedFace(boundingBox: box, featureVector: vector))
                }
            }
        }

        return PhotoVisionAnalysisResult(
            ocrText: ocrText,
            sceneLabels: labelSet,
            faces: detectedFaces,
            takenAt: takenAt
        )
    }

    private static func extractFaceVector(from cgImage: CGImage, normalizedBox: CGRect) -> [Float] {
        guard let crop = cropFace(from: cgImage, normalizedBox: normalizedBox) else {
            return []
        }

        let featureRequest = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: crop, options: [:])
        if (try? handler.perform([featureRequest])) != nil,
           let observation = featureRequest.results?.first as? VNFeaturePrintObservation,
           let vector = compactVector(from: observation, targetDim: 128),
           !vector.isEmpty {
            return PhotoFaceClusteringEngine.normalize(vector)
        }

        return fallbackDescriptor(from: crop)
    }

    private static func cropFace(from image: CGImage, normalizedBox: CGRect) -> CGImage? {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        guard width > 0, height > 0 else { return nil }

        let padX = normalizedBox.width * 0.15
        let padY = normalizedBox.height * 0.15
        let x = max(0, (normalizedBox.origin.x - padX) * width)
        let w = min(width - x, (normalizedBox.width + padX * 2) * width)
        // Vision origin is bottom-left; CGImage origin is top-left.
        let topY = (1.0 - (normalizedBox.origin.y + normalizedBox.height + padY)) * height
        let y = max(0, topY)
        let h = min(height - y, (normalizedBox.height + padY * 2) * height)
        let rect = CGRect(x: x, y: y, width: w, height: h).integral
        guard rect.width >= 28, rect.height >= 28 else { return nil }
        return image.cropping(to: rect)
    }

    private static func compactVector(from observation: VNFeaturePrintObservation, targetDim: Int) -> [Float]? {
        let count = observation.elementCount
        guard count > 0 else { return nil }

        var raw: [Float] = []
        raw.reserveCapacity(count)

        switch observation.elementType {
        case .float:
            observation.data.withUnsafeBytes { ptr in
                let floats = ptr.bindMemory(to: Float.self)
                raw.append(contentsOf: floats.prefix(count))
            }
        case .double:
            observation.data.withUnsafeBytes { ptr in
                let doubles = ptr.bindMemory(to: Double.self)
                raw.append(contentsOf: doubles.prefix(count).map(Float.init))
            }
        default:
            return nil
        }

        guard !raw.isEmpty else { return nil }
        if raw.count <= targetDim {
            return raw
        }

        // Average-pool into targetDim buckets to keep CloudKit index payload compact.
        var pooled = [Float](repeating: 0, count: targetDim)
        let strideSize = Double(raw.count) / Double(targetDim)
        for bucket in 0..<targetDim {
            let start = Int(Double(bucket) * strideSize)
            let end = min(raw.count, max(start + 1, Int(Double(bucket + 1) * strideSize)))
            var sum: Float = 0
            for idx in start..<end {
                sum += raw[idx]
            }
            pooled[bucket] = sum / Float(end - start)
        }
        return pooled
    }

    private static func fallbackDescriptor(from cgImage: CGImage) -> [Float] {
        let grid = 8
        let colorSpace = CGColorSpaceCreateDeviceGray()
        var pixels = [UInt8](repeating: 0, count: grid * grid)
        guard let context = CGContext(
            data: &pixels,
            width: grid,
            height: grid,
            bitsPerComponent: 8,
            bytesPerRow: grid,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return []
        }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: grid, height: grid))
        return PhotoFaceClusteringEngine.normalize(pixels.map { Float($0) / 255.0 })
    }
}
