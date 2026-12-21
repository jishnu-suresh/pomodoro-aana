import AppKit

/// 48x46 pixel grids, generated from the mockup reference.
/// O outline, G body, L highlight, S shading, P inner ear, Q inner ear shadow, C cheek, W toenail.
enum ElephantPixels {
    static let body: [String] = [
        "................................................",
        "................................................",
        ".......................O.O......................",
        "......................O.O.O.....................",
        "...................OOOOOOOOOO...................",
        ".................OOGGGGGGGGGGOO.................",
        ".........O.....OOGLLLGGGGGGGGGGOO.....O.........",
        "......OOOGOOO.OGGLLLLLGGGGGGGGGGGO.OOOGOOO......",
        ".....OGGGGGGGOGGGLLLLLGGGGGGGGGGGGOGGGGGGGO.....",
        "....OLLLGGGGOGGGGLLLLGGGGGGGGGGGGGGOLGGGGGGO....",
        "...OGLLLQPPPOGGGGGGLGGGGGGGGGGGGGGGOPPPQGGGGO...",
        "..OGGLLQQPPOGGGGGGGGGGGGGGGGGGGGGGGGOPPQQGGGGO..",
        "..OGGGQQQPPOGGGGGGGGGGSSGSSGGGGGGGGGOPPQQQGGGO..",
        ".OGGGGQQQPPOGGGGGGGGGGGGGGGGGGGGGGGGOPPQQQGGGGO.",
        ".OGGGGQQQPPOGGGGGGGGGGGGGGGGGGGGGGGGOPPQQQGGGGO.",
        ".OGGGQQQQPPOGGGGGGGGGGGGGGGGGGGGGGGGOPPQQQQGGGO.",
        ".OGGGQQQQPPOGGGGGGGGGOGGGGOGGGGGGGGGOPPQQQQGGGO.",
        ".OGGGQQQQPPOGGGGGGGGGOGGGSOGGGGGGGGGOPPQQQQGGGO.",
        ".OGGGQQQQPPOGGGCGGGGGGOSSOGGGGGGGCGGOPPQQQQGGGO.",
        ".OGGGQQQQPPOGGCCCGGGGGOGGOGGGGGGCCCGOPPQQQQGGGO.",
        ".OGGGGQQQPPOSSCCCGGGGGOSSOGGGGGGCCCSOPPQQQGGGGO.",
        "..OGGGQQQPPPOSGGGGGGGGOGGOGGGGGGGGSOPPPQQQGGGO..",
        "..OSGGQQQPPPOSSGGGGGGGOSSOGOOGGGSSSOPPPQQQGSSO..",
        "...OSGGQQPPPPOSSGGGGGOOGGSOSSOSSSSOPPPPQQSSSO...",
        "....OSGGQPPPPSOSSGGGGGOOGSSSSOSSSOSPPPPQSSSO....",
        ".....OSSSSSSSO.OOSSGGSSOOSSSOSSOO.OSSSSSSSO.....",
        "......OOOSOOO.OGGOOSSSSSSOOOOOOGGO.OOOSOOO......",
        ".........O...OGGLLLOOOOOOOOOOGGGGGO...O.........",
        "............OGGGGLLLLGGGGGGGGGGGGGGO............",
        "...........OGGGGGGGGGGGGGGGGGGGGGGGGO...........",
        "..........OGGGGGGGGGGGGGGGGGGGGGGGGGGO..........",
        "..........OGGGGGGGGGGGGGGGGGGGGGGGGGGO......O...",
        "..........OGGGGGGGGGGGGGGGGGGGGGGGGGGO.....OGO..",
        "..........OGGGGGGGGGGGGGGGGGGGGGGGGGGO....OGSGO.",
        "..........OGGGGGGGGGGGGGGGGGGGGGGGGGGO....OGGSO.",
        "..........OGGGGGGGGGGGGGGGGGGGGGGGGGGO.....OGO..",
        "..........OOOOOOGGGGGGGGGGGGGGGGOOOOOO...OOOO...",
        "........OOGGGGGGOOGGGGGGGGGGGGOOGGGGGGOOOOO.....",
        ".......OGGGGGGGGGGOGGGGGGGGGGOGGGGGGGGGGO.......",
        ".......OGGGGGGGGGGOGGGGGGGGGGOGGGGGGGGGGO.......",
        "......OGGGGGGGGGGGGOGGGGGGGGOGGGGGGGGGGGGO......",
        ".......OGWWGGGGWWGOGGGGSSSSSSOGWWGGGGWWGO.......",
        ".......OGWWGWWGWWGOSSSSSSSSSSOGWWGWWGWWGO.......",
        "........OOGGGGSSOOOOOOOOOOOOOOOOGGGGSSOO........",
        "..........OOOOOO................OOOOOO..........",
        "................................................"
    ]
    static let arms: [String] = [
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................OO............OO................",
        "...............OGGO..........OGGO...............",
        "..............OGGGGO........OGGGGO..............",
        "..............OGGGGO........OGGGGO..............",
        "..............OGGGGO........OGGGGO..............",
        "..............OGGGGO........OGGGGO..............",
        "..............OGGGGO........OGGGGO..............",
        "...............OGSO..........OGSO...............",
        "................OO............OO................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................"
    ]
}

/// Small pixel elephant face for the menu bar, drawn as vector squares so it stays crisp.
enum MenuBarIcon {
    static let rows: [String] = [
        "..OOO........OOO..",
        ".OGPPO.OOOO.OPPGO.",
        "OGPPPOOGGGGOOPPPGO",
        "OGPPPOGGGGGGOPPPGO",
        "OGPPOGGOGGOGGOPPGO",
        "OGPPOGGGGGGGGOPPGO",
        ".OGPOGGGGGGGGOPGO.",
        "..OOOGGGGGGGGOOO..",
        "....OOGGGGGGOO....",
        "......OGGGO.......",
        "......OGGO........",
        "......OGGO..OO....",
        "......OGGOOOGO....",
        ".......OGGGGO.....",
        "........OOOO......"
    ]

    static let image: NSImage = {
        let cell: CGFloat = 1.1
        let size = NSSize(width: CGFloat(rows[0].count) * cell, height: CGFloat(rows.count) * cell)
        let image = NSImage(size: size, flipped: true) { _ in
            for (y, row) in rows.enumerated() {
                for (x, char) in row.enumerated() {
                    let color: NSColor
                    switch char {
                    case "O": color = NSColor(red: 0.055, green: 0.075, blue: 0.16, alpha: 1)
                    case "G": color = NSColor(red: 0.70, green: 0.74, blue: 0.90, alpha: 1)
                    case "P": color = NSColor(red: 1.0, green: 0.63, blue: 0.63, alpha: 1)
                    default: continue
                    }
                    color.setFill()
                    NSRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell).fill()
                }
            }
            return true
        }
        image.isTemplate = false
        return image
    }()
}
