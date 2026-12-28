// 没连 AI、或者 AI 没配成时的兜底：颜色照封面取，字体先看曲风，曲风看不出来（比如 Pop）就按封面的明暗浓淡定
enum Match {
    static let genres: [(String, String)] = [("rap", "futura_condensed"), ("hip", "futura_condensed"), ("country", "rockwell"), ("metal", "luminari"), ("rock", "impact"), ("electro", "avenir_italic"), ("dance", "avenir_italic"), ("jazz", "cochin"), ("classical", "didot"), ("soul", "phosphate"), ("folk", "typewriter"), ("r&b", "didot"), ("latin", "signpainter")]
    static func font(_ g: [String]) -> String { for x in g { let x = x.lowercased(); if let h = genres.first(where: { x.contains($0.0) }) { return h.1 } }; return "" }
}
