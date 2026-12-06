import CoreImage.CIFilterBuiltins
import SwiftUI

/// Apple TV has no browser, so web pages are handed to the viewer's phone as a QR code.
struct QRCode: View {
    let url: URL
    var size: CGFloat = 220

    var body: some View {
        if let image = Self.image(for: url) {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: size, height: size)
                .padding(16)
                .background(.white, in: .rect(cornerRadius: 12))
        }
    }

    private static func image(for url: URL) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        guard let image = filter.outputImage else { return nil }
        return CIContext().createCGImage(image, from: image.extent)
    }
}
