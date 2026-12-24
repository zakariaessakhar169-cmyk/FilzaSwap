import SwiftUI

/// Custom-drawn folder and file-type icons (no default system SF symbol set).
struct FolderShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let tabH = rect.height * 0.24
        p.move(to: CGPoint(x: 0, y: tabH))
        p.addLine(to: CGPoint(x: rect.width * 0.34, y: tabH))
        p.addLine(to: CGPoint(x: rect.width * 0.43, y: 0))
        p.addLine(to: CGPoint(x: rect.width * 0.62, y: 0))
        p.addLine(to: CGPoint(x: rect.width * 0.71, y: tabH))
        p.addLine(to: CGPoint(x: rect.width, y: tabH))
        p.addLine(to: CGPoint(x: rect.width, y: rect.height * 0.82))
        p.addQuadCurve(to: CGPoint(x: rect.width * 0.86, y: rect.height),
                       control: CGPoint(x: rect.width, y: rect.height))
        p.addLine(to: CGPoint(x: rect.width * 0.14, y: rect.height))
        p.addQuadCurve(to: CGPoint(x: 0, y: rect.height * 0.82),
                       control: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        return p
    }
}

struct DocShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = rect.width * 0.24
        p.move(to: CGPoint(x: c, y: 0))
        p.addLine(to: CGPoint(x: rect.width - c, y: 0))
        p.addLine(to: CGPoint(x: rect.width, y: c))
        p.addLine(to: CGPoint(x: rect.width, y: rect.height - c))
        p.addQuadCurve(to: CGPoint(x: rect.width - c, y: rect.height),
                       control: CGPoint(x: rect.width, y: rect.height))
        p.addLine(to: CGPoint(x: c, y: rect.height))
        p.addQuadCurve(to: CGPoint(x: 0, y: rect.height - c),
                       control: CGPoint(x: 0, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: c))
        p.addQuadCurve(to: CGPoint(x: c, y: 0), control: CGPoint(x: 0, y: 0))
        p.closeSubpath()
        return p
    }
}

struct FileTypeIcon: View {
    let type: FileType
    let name: String
    var size: CGFloat = 40

    private var tint: Color {
        switch type {
        case .folder:   return .yellow
        case .symlink:  return .cyan
        case .text:     return .blue
        case .json:     return .green
        case .plist:    return .orange
        case .sqlite:   return .indigo
        case .image:    return .pink
        case .audio:    return .teal
        case .video:    return .purple
        case .pdf:      return .red
        case .zip:      return .indigo
        case .gzip:     return .brown
        case .tar:      return .brown
        case .rar:      return .mint
        case .deb:      return .green
        case .ipa:      return .blue
        case .tipa:     return .blue
        case .executable: return .gray
        case .other:    return .secondary
        }
    }

    private var badge: String {
        switch type {
        case .folder: return ""
        case .symlink: return "↗"
        case .text: return "TXT"
        case .json: return "{}"
        case .plist: return "PL"
        case .sqlite: return "DB"
        case .image: return "IMG"
        case .audio: return "AUD"
        case .video: return "VID"
        case .pdf: return "PDF"
        case .zip: return "ZIP"
        case .gzip: return "GZ"
        case .tar: return "TAR"
        case .rar: return "RAR"
        case .deb: return "DEB"
        case .ipa: return "IPA"
        case .tipa: return "TIPA"
        case .executable: return "BIN"
        case .other:
            let ext = name.pathExtension.uppercased()
            return ext.count > 4 ? String(ext.prefix(4)) : (ext.isEmpty ? "·" : ext)
        }
    }

    var body: some View {
        ZStack {
            if type == .folder {
                FolderShape()
                    .fill(tint.opacity(0.22))
                FolderShape()
                    .stroke(tint.opacity(0.9), lineWidth: 1.2)
                FolderShape()
                    .fill(tint.opacity(0.18))
                    .padding(.top, size * 0.16)
            } else {
                DocShape().fill(tint.opacity(0.16))
                DocShape().stroke(tint.opacity(0.9), lineWidth: 1.1)
                Text(badge)
                    .font(.system(size: size * 0.18, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(Text(name))
    }
}
