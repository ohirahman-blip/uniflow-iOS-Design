import SwiftUI

struct UFIcon: View {
  static let aliases = [
    "arrow.clockwise": "RefreshCw", "arrow.left": "ArrowLeft", "bell": "Bell",
    "book.closed": "BookOpen", "books.vertical": "Library", "calendar": "CalendarDays",
    "calendar.badge.clock": "CalendarClock", "checklist": "ClipboardList", "checkmark": "Check",
    "checkmark.bubble": "MessageCircle", "checkmark.circle": "CircleCheck",
    "checkmark.shield": "ShieldCheck", "chevron.right": "ChevronRight", "circle.fill": "Circle",
    "clock": "Clock3", "clock.arrow.circlepath": "History", "envelope": "Mail",
    "exclamationmark.icloud": "CloudAlert", "externaldrive": "Database",
    "externaldrive.connected.to.line.below": "HardDrive", "eye.slash": "EyeOff",
    "gearshape": "Settings", "graduationcap": "GraduationCap", "iphone": "Smartphone",
    "line.3.horizontal.decrease": "ListFilter", "list.bullet.clipboard": "ClipboardList",
    "paintpalette": "Palette", "pencil": "PenLine", "pencil.and.list.clipboard": "NotebookPen",
    "person": "User", "person.2": "Users", "photo": "Image", "play.fill": "Play", "plus": "Plus",
    "point.3.connected.trianglepath.dotted": "Network", "slider.horizontal.3": "Settings2",
    "sparkles": "Sparkles", "speaker.wave.2": "Volume2", "square.and.arrow.down": "Download",
    "square.and.arrow.up": "Upload", "target": "Target", "text.book.closed": "Book",
    "timer": "Timer", "trash": "Trash2", "xmark.circle": "CircleX", "tray": "Inbox",
    "calendar.badge.plus": "CalendarPlus", "square.stack.3d.up": "Layers2",
  ]
  static let paths: [String: Path] = {
    guard let url = Bundle.main.url(forResource: "Lucide", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let icons = try? JSONDecoder().decode([String: [[CGFloat]]].self, from: data)
    else { return [:] }
    return icons.mapValues { steps in
      var path = Path()
      for a in steps {
        func p(_ i: Int) -> CGPoint { CGPoint(x: a[i], y: a[i + 1]) }
        switch a[0] {
        case 0: path.move(to: p(1))
        case 1: path.addLine(to: p(1))
        case 2: path.addCurve(to: p(5), control1: p(1), control2: p(3))
        case 3: path.addQuadCurve(to: p(3), control: p(1))
        case 4: path.closeSubpath()
        case 5: path.addEllipse(in: CGRect(x: a[1], y: a[2], width: a[3], height: a[4]))
        case 6:
          path.addRoundedRect(
            in: CGRect(x: a[1], y: a[2], width: a[3], height: a[4]),
            cornerSize: CGSize(width: a[5], height: a[5]))
        default: break
        }
      }
      return path
    }
  }()
  let name: String, size: CGFloat
  init(_ name: String, _ size: CGFloat = 18) {
    self.name = name
    self.size = size
  }
  var body: some View {
    Group {
      if let path = Self.paths[Self.aliases[name] ?? name] {
        path.applying(CGAffineTransform(scaleX: size / 24, y: size / 24))
          .stroke(style: StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round))
      } else {
        Image(systemName: name).font(.system(size: size))
      }
    }.frame(width: size, height: size).accessibilityHidden(true)
  }
}

struct UFAction: View {
  let title: String
  let icon: String
  let action: () -> Void
  init(_ title: String, _ icon: String, action: @escaping () -> Void) {
    self.title = title
    self.icon = icon
    self.action = action
  }
  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        UFIcon(icon, 17)
        Text(title)
      }
    }
  }
}
