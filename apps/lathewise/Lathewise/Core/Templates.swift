import Foundation

/// One-tap starting shapes. They are ordinary profiles: every number stays editable.
enum ProfileTemplate: String, CaseIterable, Identifiable, Codable {
    case stepFillet, ballEnd, taperToArc, outerArcGroove, innerArcGroove, blindBoreCorner, twoArcs
    var id: String { rawValue }

    var isInternal: Bool { self == .innerArcGroove || self == .blindBoreCorner }

    var stock: Double {
        switch self {
        case .stepFillet: return 40
        case .ballEnd: return 32
        case .taperToArc: return 32
        case .outerArcGroove: return 32
        case .innerArcGroove: return 96
        case .blindBoreCorner: return 18
        case .twoArcs: return 40
        }
    }

    var profile: Profile {
        switch self {
        case .stepFillet:
            return Profile(startX: 0, startZ: 0, elements: [
                Element.point(20, 0).with(corner: .chamfer, 1),
                Element.zLine(20, to: -20).with(corner: .round, 2),
                Element.xLine(-20, to: 36).with(corner: .chamfer, 1),
                Element.zLine(36, to: -40),
            ])
        case .ballEnd:
            return Profile(startX: 0, startZ: 0, elements: [
                .arcCenter(cx: 0, cz: -12, r: 12, cw: false),
                Element.zLine(20, to: -40),
                Element.xLine(-40, to: 30),
            ])
        case .taperToArc:
            return Profile(startX: 0, startZ: 0, elements: [
                Element.point(16, 0).with(corner: .chamfer, 1),
                Element.zLine(16, to: -10).with(corner: .round, 2),
                Element.angled(15).with(corner: .round, 3),
                Element.zLine(30, to: -40),
            ])
        case .outerArcGroove:
            return Profile(startX: 30, startZ: 0, elements: [
                .zLine(30),
                .arcCenter(cx: 30, cz: -20, r: 5, cw: true),
                .zLine(30, to: -40),
            ])
        case .innerArcGroove:
            return Profile(startX: 100, startZ: 0, elements: [
                .zLine(100),
                .arcCenter(cx: 100, cz: -30, r: 10, cw: false),
                .zLine(100, to: -60),
            ])
        case .blindBoreCorner:
            return Profile(startX: 40, startZ: 0, elements: [
                Element.zLine(40, to: -30).with(corner: .round, 3),
                Element.xLine(-30, to: 20),
            ])
        case .twoArcs:
            return Profile(startX: 0, startZ: 0, elements: [
                .arcCenter(cx: 0, cz: -15, r: 15, cw: false),
                .arcCenter(cx: 30, cz: -35, r: 10, cw: true, toX: 10),
                Element.zLine(10, to: -50),
                Element.xLine(-50, to: 36),
            ])
        }
    }
}

/// G/M code reference (FANUC 0i-TF lathe and GSK 980TDb share these meanings).
enum CodeReference {
    static let codes: [String] = [
        "G00", "G01", "G02", "G03", "G04", "G28", "G32", "G40", "G41", "G42", "G50", "G70", "G71", "G72", "G73",
        "G74", "G75", "G76", "G90", "G92", "G94", "G96", "G97", "G98", "G99",
        "M00", "M01", "M03", "M04", "M05", "M08", "M09", "M30", "M98", "M99",
    ]
}
