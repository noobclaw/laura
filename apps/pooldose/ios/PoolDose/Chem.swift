import Foundation

enum Chem {
    static let liters = 3.78541
    static let shapes = ["rect","roundpool","oval","kidney"]
    static let products = ["liquid10","liquid125","hypo65","hypo73","acid31","acid14","ta31","ta14","baking","ash","calcium77","calcium100","stabilizer","salt","boric"]
    static let fields = ["fc","fc","fc","fc","ph","ph","ta","ta","ta","ph","ch","ch","cya","salt","boron"]
    static let units = ["fl oz","fl oz","oz wt","oz wt","fl oz","fl oz","fl oz","fl oz","oz wt","oz wt","oz wt","oz wt","oz wt","lb","lb"]

    private static func lookup(_ x: Double, _ xs: [Double], _ ys: [Double]) -> Double {
        if x <= xs[0] { return ys[0] }
        for i in 1..<xs.count where x <= xs[i] {
            return ys[i-1] + (ys[i]-ys[i-1]) * (x-xs[i-1]) / (xs[i]-xs[i-1])
        }
        return ys[ys.count-1]
    }
    static func carbonate(_ ph: Double, _ ta: Double, _ cya: Double) -> Double {
        max(1, ta - cya * lookup(ph,[7,7.2,7.4,7.6,7.8,8],[0.22,0.26,0.30,0.33,0.35,0.36]))
    }
    static func lsi(_ ph: Double, _ temp: Double, _ ch: Double, _ ta: Double, _ cya: Double, _ tds: Double) -> Double {
        let tf = lookup(temp,[32,53,66,76,84,94,105],[0,0.3,0.5,0.6,0.7,0.8,0.9])
        let solids = tds < 1000 ? 12.1 : tds < 3000 ? 12.2 : tds < 6000 ? 12.3 : 12.4
        return ph + tf + log10(max(1,ch)) - 0.4 + log10(carbonate(ph,ta,cya)) - solids
    }
    static func zone(_ n: Double) -> Int { n < -0.3 ? -1 : n > 0.3 ? 1 : 0 }
    static func targets(_ cya: Double, _ swg: Bool) -> [Int] {
        [max(swg ? 3 : 2, Int((cya * (swg ? 0.05 : 0.075)).rounded())),
         max(swg ? 5 : 4, Int((cya * (swg ? 0.075 : 0.115)).rounded())),
         max(10, Int((0.4*cya).rounded()))]
    }
    static func volume(_ shape: String, _ l: Double, _ w: Double, _ depth: Double, _ b: Double) -> Double {
        let area: Double
        switch shape {
        case "rect": area = l*w
        case "roundpool": area = .pi*l*l/4
        case "oval": area = .pi*l*w/4
        case "kidney": area = 0.45*(w+b)*l
        default: preconditionFailure(shape)
        }
        return area * depth * 7.48052
    }
    static func dose(_ product: String, _ gal: Double, _ change: Double, _ ta: Double) -> Double {
        let factor: Double
        switch product {
        case "liquid10": factor = 12.8
        case "liquid125": factor = 10.24
        case "hypo65": factor = 2.05
        case "hypo73": factor = 1.83
        case "acid31","acid14": factor = (product == "acid31" ? 60 : 120)*max(0.5,min(2,ta/100))
        case "ta31": factor = 2.56
        case "ta14": factor = 5.12
        case "baking": factor = 2.24
        case "ash": factor = 30*ta/100
        case "calcium77": factor = 2
        case "calcium100": factor = 1.488
        case "stabilizer": factor = 1.3
        case "salt": factor = 0.0835
        case "boric": factor = 24.0/50
        default: preconditionFailure(product)
        }
        return factor * max(0,change) * gal / 10000
    }
    static func convert(_ unit: String, _ metric: Bool) -> (Double,String) {
        if !metric { return (1,unit) }
        switch unit {
        case "lb": return (0.45359237,"kg")
        case "fl oz": return (29.5735295625,"mL")
        default: return (28.349523125,"g")
        }
    }
}
