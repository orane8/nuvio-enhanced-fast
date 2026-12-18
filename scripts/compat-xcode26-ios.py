"""Remove references to iOS 27.1-only foldable/vertical-bar APIs so the Swift shell
compiles with Xcode 26 SDKs. These APIs only affect foldable hardware."""
from pathlib import Path

p = Path("iosApp/iosApp/ContentView.swift")
s = p.read_text()

old = """        if #available(iOS 27.1, *) {
            registerForTraitChanges(UITraitCollection.systemTraitsAffectingVerticalBarEdge) {
                (controller: RootComposeViewController, _: UITraitCollection) in
                controller.updateVerticalBar()
            }
            if hinge != nil {
                view.addInteraction(UIHingeInteraction { [weak self] _, update in
                    self?.isHalfOpen = update.hinge?.status == .partiallyOpen
                    self?.updateFold()
                })
            }
        }
"""
assert s.count(old) == 1, "trait/hinge block not found"
s = s.replace(old, "")

old = """        guard #available(iOS 27.1, *), isHalfOpen,
              let fold = view.reservedRegions(kind: .division).first(where: { $0.frame.width > $0.frame.height })
        else {
            hinge.clear()
            return
        }
"""
assert s.count(old) == 1, "fold block not found"
s = s.replace(old, """        hinge.clear()
        if true {
            return
        }
""")

old = """        guard #available(iOS 27.1, *) else { return .zero }
"""
assert s.count(old) == 1, "vertical bar insets guard not found"
s = s.replace(old, """        return .zero
""")

old = """        if #available(iOS 27.1, *), disabled {
            toolbarVerticalBehavior(.disabled)
        } else {
"""
assert s.count(old) == 1, "toolbar vertical behavior block not found"
s = s.replace(old, """        if false {
        } else {
""")

assert "27.1" not in s, "iOS 27.1 references remain"
p.write_text(s)
print("Removed iOS 27.1-only APIs for older SDKs")
