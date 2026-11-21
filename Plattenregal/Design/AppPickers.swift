import SwiftUI

/// A choice between a few options. The chosen one sits on a pill that, on a
/// new choice, travels there like a drop: the edge in front runs ahead on a
/// taut spring (`AppStyle.pillLeadAnimation`), the one behind follows on a
/// softer one (`pillTrailAnimation`), so the pill stretches on the way and
/// pulls itself together at the new option. It is one pill for the whole
/// row, so never two half-shown pills; the labels take the pill's color
/// exactly where it covers them (masked by the same shape), so no text is
/// ever doubled. With "Bewegung reduzieren" the pill fades out and in at
/// the new option in the beat of a page switch instead. The same in both
/// designs: in Modern a Liquid Glass lens (never a gray or blue fill, no
/// rim) with the label semibold in the text color, in Klassisch cream paper.
/// In the toolbar the toolbar's bar is the background (`glass: false`, see
/// `toolbarBar`); anywhere else it brings its own capsule.
struct GlassSegmentedPicker<Value: Hashable, Label: View>: View {
    @Binding var selection: Value
    let options: [Value]
    var glass = true
    var small = false
    /// A faint line between neighbouring options (e.g. the cabinet tabs).
    var separators = false
    /// Right-click on an option, with the click position (see `onSecondaryClick`).
    var secondaryClick: ((Value, UnitPoint) -> Void)? = nil
    /// Once, when shown: a light runs one lap around the row (see `LightRun`).
    /// `true` while it is still due; `lightRunStarted` then takes it back, so
    /// a rebuilt view doesn't run it again. `nil` (all other pickers): no
    /// light and no layer for it.
    var lightRunDue: Bool? = nil
    var lightRunStarted: () -> Void = {}
    @ViewBuilder let label: (Value) -> Label

    /// The option the pill stands on or travels to. Follows `selection` in
    /// `onChange`, so the direction of travel is known when the edges move;
    /// nil only until the picker appears.
    @State private var shown: Value?
    @State private var movingRight = true
    /// Off until the first switch: the pill appears where it belongs
    /// instead of sliding in from the row's edge when the options are measured.
    @State private var animatesEdges = false
    /// Only with "Bewegung reduzieren": the pill fading out before it jumps.
    @State private var pillFaded = false
    /// Each option's width. Positions are added up from these instead of
    /// measured: a measured position follows whatever moves the row (in
    /// Klassisch the toolbar shifts the bar animated when the search comes
    /// or goes), and the label masks lagged behind the pill.
    @State private var widths: [Value: CGFloat] = [:]

    var body: some View {
        let row = HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element) { index, option in
                if separators && index > 0 {
                    // Holds the place; the line is drawn beneath the pill (below).
                    ControlSeparator(small: small).hidden()
                }
                Button { selection = option } label: {
                    label(option)
                        .foregroundStyle(unselectedStyle)
                        .padding(.horizontal, small ? AppStyle.itemSpacing : AppStyle.rowSpacing)
                        .frame(height: rowHeight)
                        // Gone where the pill covers it: there its copy in the
                        // pill's color stands (below).
                        .mask { pillMask(for: option, inverted: true) }
                        // The copy on the pill. Semibold in Modern: only this
                        // copy – the regular label sets the width, so the
                        // neighbours never shift and the few points more fit
                        // in the pill's inset.
                        .background {
                            label(option)
                                .fontWeight(AppStyle.isAtelier ? nil : AppStyle.selectedOptionWeight)
                                .fixedSize()
                                .foregroundStyle(selectedStyle)
                                .accessibilityHidden(true)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .mask { pillMask(for: option, inverted: false) }
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widths[option] = $0 }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == selection ? .isSelected : [])
                .modifier(OptionalSecondaryClick(action: secondaryClick.map { click in { click(option, $0) } }))
            }
        }
        .background(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                separatorLines
                pillLayer(pillFill)
            }
        }
        .font(small ? .callout : .body)
        .fixedSize()
        // Taken over right away: until then the pill follows `selection`
        // directly, and the first switch would jump there unanimated.
        .onAppear { shown = selection }
        .onChange(of: selection) { old, new in move(from: old, to: new) }
        // A group: a label given to the picker (`.accessibilityLabel("Modus")`)
        // names the group instead of replacing every option's name.
        .accessibilityElement(children: .contain)
        if glass {
            row.padding(.horizontal, AppStyle.controlInset)
                .background {
                    if AppStyle.isAtelier {
                        RoundedRectangle(cornerRadius: AppStyle.atelierControlRadius).fill(AtelierPalette.soft)
                            .overlay(RoundedRectangle(cornerRadius: AppStyle.atelierControlRadius).strokeBorder(AtelierPalette.border, lineWidth: AppStyle.borderWidth))
                    }
                }
                .glassEffect(AppStyle.isAtelier ? .identity : .regular.interactive(), in: .capsule)
                .overlay {
                    if let lightRunDue {
                        if AppStyle.isAtelier {
                            LightRun(shape: RoundedRectangle(cornerRadius: AppStyle.atelierControlRadius), isDue: lightRunDue, started: lightRunStarted)
                        } else {
                            LightRun(shape: Capsule(), isDue: lightRunDue, started: lightRunStarted)
                        }
                    }
                }
        } else {
            row
        }
    }

    // MARK: The pill

    private var current: Value { shown ?? selection }
    private var rowHeight: CGFloat { small ? AppStyle.smallControlHeight : AppStyle.controlHeight }
    /// The hidden separators between the options take this much room.
    private var separatorWidth: CGFloat { separators ? AppStyle.borderWidth : 0 }

    /// Where an option starts in the row and how wide it is; nil until all
    /// options before it are measured.
    private func span(of option: Value) -> (minX: CGFloat, width: CGFloat)? {
        var x: CGFloat = 0
        for candidate in options {
            guard let width = widths[candidate] else { return nil }
            if candidate == option { return (x, width) }
            x += width + separatorWidth
        }
        return nil
    }

    private var rowWidth: CGFloat {
        options.reduce(0) { $0 + (widths[$1] ?? 0) } + separatorWidth * CGFloat(max(0, options.count - 1))
    }
    private var left: CGFloat { span(of: current)?.minX ?? 0 }
    private var right: CGFloat { span(of: current).map { $0.minX + $0.width } ?? 0 }
    /// The edge in front of the travel leads, the one behind trails.
    private var leftAnimation: Animation? { animatesEdges ? (movingRight ? AppStyle.pillTrailAnimation : AppStyle.pillLeadAnimation) : nil }
    private var rightAnimation: Animation? { animatesEdges ? (movingRight ? AppStyle.pillLeadAnimation : AppStyle.pillTrailAnimation) : nil }

    private func move(from old: Value, to new: Value) {
        if AppStyle.reduceMotion {
            animatesEdges = false
            withAnimation(AppStyle.pageOutAnimation) { pillFaded = true } completion: {
                shown = selection
                withAnimation(AppStyle.pageInAnimation) { pillFaded = false }
            }
        } else {
            movingRight = (options.firstIndex(of: new) ?? 0) > (options.firstIndex(of: old) ?? 0)
            animatesEdges = true
            shown = new
        }
    }

    private var pillShape: AnyShape {
        AppStyle.isAtelier ? AnyShape(RoundedRectangle(cornerRadius: AppStyle.atelierControlRadius - AppStyle.controlInset)) : AnyShape(Capsule())
    }

    @ViewBuilder private var pillFill: some View {
        if AppStyle.isAtelier {
            pillShape.fill(glass ? AtelierPalette.surface : AtelierPalette.toolbarSelection)
        } else {
            Color.clear.glassEffect(.regular, in: .capsule)
        }
    }

    /// Anything shaped and placed like the pill, across the whole row: each
    /// edge on its own spring. The pill and both label masks go through here,
    /// so they move as one.
    private func pillLayer(_ content: some View) -> some View {
        content
            .modifier(PillEdgeInset(edge: .leading, inset: left))
            .animation(leftAnimation, value: left)
            .modifier(PillEdgeInset(edge: .trailing, inset: rowWidth - right))
            .animation(rightAnimation, value: right)
            .padding(.vertical, AppStyle.controlInset)
            .frame(width: rowWidth, height: rowHeight)
            .opacity(span(of: current) == nil || pillFaded ? 0 : 1)
    }

    /// The pill seen from one option's area: what of the option it covers,
    /// or (`inverted`) what it leaves free.
    private func pillMask(for option: Value, inverted: Bool) -> some View {
        let span = span(of: option) ?? (0, 0)
        let pill = pillLayer(pillShape)
            .offset(x: -span.minX)
            .frame(width: span.width, height: rowHeight, alignment: .topLeading)
        return Group {
            if inverted {
                Rectangle().overlay { pill.blendMode(.destinationOut) }.compositingGroup()
            } else {
                pill
            }
        }
    }

    /// The lines between the options, beneath the pill. Not beside the
    /// chosen option: the pill marks its own edges, and a line would touch it.
    @ViewBuilder private var separatorLines: some View {
        if separators {
            ForEach(Array(options.enumerated().dropFirst()), id: \.element) { index, option in
                if let span = span(of: option) {
                    ControlSeparator(small: small)
                        .opacity(current == option || current == options[index - 1] ? 0 : 1)
                        .animation(AppStyle.pageOutAnimation, value: current)
                        .position(x: span.minX - separatorWidth / 2, y: rowHeight / 2)
                }
            }
        }
    }

    private var selectedStyle: AnyShapeStyle {
        AppStyle.isAtelier ? AnyShapeStyle(glass ? AtelierPalette.ink : AtelierPalette.toolbarInk) : AnyShapeStyle(.primary)
    }

    private var unselectedStyle: AnyShapeStyle {
        glass ? (AppStyle.isAtelier ? AnyShapeStyle(AtelierPalette.muted) : AnyShapeStyle(.secondary)) : AppStyle.toolbarLabel
    }
}

/// One edge of the selection pill, set in from the row's edge. Animatable,
/// so each edge runs on its own spring, and never beyond the row: the edge
/// in front overshoots a little, and at the first or last option it would
/// leave the bar – there the pill presses flat against the end instead.
private struct PillEdgeInset: ViewModifier, Animatable {
    let edge: Edge.Set
    var inset: CGFloat
    var animatableData: CGFloat {
        get { inset }
        set { inset = newValue }
    }
    func body(content: Content) -> some View {
        content.padding(edge, max(0, inset))
    }
}

/// The faint line between neighbouring parts of a bar: the cabinet tabs,
/// the page switch and the search in the toolbar.
struct ControlSeparator: View {
    var small = false
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(width: AppStyle.borderWidth, height: small ? 12 : 14)
    }
}

private struct OptionalSecondaryClick: ViewModifier {
    let action: ((UnitPoint) -> Void)?
    func body(content: Content) -> some View {
        if let action { content.onSecondaryClick(perform: action) } else { content }
    }
}

/// A choice from a longer list, as a menu behind a Liquid Glass button that
/// shows the current value – the native pop-up button would be filled with
/// the accent color.
struct GlassMenuPicker<Value: Hashable, Options: View>: View {
    let title: String
    @Binding var selection: Value
    /// What the button shows for the current value.
    let current: String
    @ViewBuilder let options: Options

    var body: some View {
        Menu {
            Picker(title, selection: $selection) { options }
                .pickerStyle(.inline)
                .labelsHidden()
        } label: {
            HStack(spacing: AppStyle.itemSpacing) {
                Text(current)
                Image(systemName: "chevron.up.chevron.down")
                    .font(AppStyle.indicatorSymbol)
                    .foregroundStyle(.secondary)
            }
        }
        // A plain menu inside our own glass capsule: the button styles leave
        // a menu gray-filled.
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .padding(.horizontal, AppStyle.cardPadding)
        .frame(height: AppStyle.controlHeight)
        .background {
            if AppStyle.isAtelier {
                RoundedRectangle(cornerRadius: AppStyle.atelierControlRadius).fill(AtelierPalette.surface)
                    .overlay(RoundedRectangle(cornerRadius: AppStyle.atelierControlRadius).strokeBorder(AtelierPalette.border, lineWidth: AppStyle.borderWidth))
            }
        }
        .glassEffect(AppStyle.isAtelier ? .identity : .regular.interactive(), in: .capsule)
        .fixedSize()
        .accessibilityLabel(title)
    }
}

/// Grid or list, as two icons.
struct OverviewLayoutPicker: View {
    @Binding var selection: OverviewLayout

    var body: some View {
        GlassSegmentedPicker(selection: $selection, options: OverviewLayout.allCases) { layout in
            Image(systemName: layout.systemImage)
                .accessibilityLabel(layout.title)
                .help(layout.title)
        }
    }
}

/// A light running once along the rim of a control, so a choice there isn't
/// forgotten: a faint, soft glow in the accent color that starts from rest
/// while it fades in and slows down towards the end of its one lap while it
/// fades out – it glides in and out rather than starting or stopping (`AppStyle.lightRun…`). Drawn only during that lap – before and
/// after there is no layer at all, so nothing is left to render – and never
/// with reduce motion. The glow is a trimmed outline of the shape, so it
/// travels evenly along straight edges and round ends alike; it is diffuse
/// without a blur (no offscreen pass per frame): a few strokes, the wider
/// ones fainter, each brightening from its tail to its head.
struct LightRun<S: InsettableShape>: View {
    let shape: S
    /// Run once shown and settled (see `GlassSegmentedPicker.lightRunDue`).
    let isDue: Bool
    let started: () -> Void
    @State private var running = false

    private struct Phase {
        /// Where the head of the light stands on the rim, 0…1.
        var head: CGFloat = 0
        /// How much of the rim it covers; shorter as it slows down.
        var length: CGFloat = 0
        var glow: Double = 0
    }

    var body: some View {
        // A clear base, so `.task` runs before anything is drawn (an empty
        // stack may never appear).
        Color.clear.overlay {
            if running {
                let shape = shape, accent = AppStyle.accent
                // `repeating: false` would hold the first frame; the lap ends
                // dark and the layer goes right after it (below), so a
                // second one never shows.
                Color.clear.keyframeAnimator(initialValue: Phase(), repeating: true) { _, phase in
                    Self.light(phase, along: shape, in: accent)
                } keyframes: { _ in
                    let lap = AppStyle.lightRunDuration, length = AppStyle.lightRunLength
                    // Picks up speed from rest, slows to a halt at the end of the lap.
                    KeyframeTrack(\.head) {
                        CubicKeyframe(1, duration: lap, startVelocity: 0, endVelocity: 0)
                    }
                    // Grows as it speeds up, shrinks as it slows down.
                    KeyframeTrack(\.length) {
                        CubicKeyframe(length, duration: lap * 0.35)
                        LinearKeyframe(length, duration: lap * 0.2)
                        CubicKeyframe(length * 0.4, duration: lap * 0.45)
                    }
                    // Faded in over the slow start, out over the slow end.
                    KeyframeTrack(\.glow) {
                        CubicKeyframe(1, duration: lap * 0.35)
                        LinearKeyframe(1, duration: lap * 0.15)
                        CubicKeyframe(0, duration: lap * 0.5)
                    }
                }
                .task {
                    // Gone once the lap is over.
                    try? await Task.sleep(for: .seconds(AppStyle.lightRunDuration))
                    running = false
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // Starts only once the panel has settled: opening it builds its
        // content more than once, and a lap begun in the first build was cut
        // off with it. A view dropped meanwhile cancels its wait and leaves
        // the lap due for the next one.
        .task {
            guard isDue, !AppStyle.reduceMotion else { return }
            try? await Task.sleep(for: .seconds(AppStyle.lightRunDelay))
            guard !Task.isCancelled else { return }
            started()
            running = true
        }
    }

    /// Slices of the stretch behind the head, from faint at the tail to the
    /// head; each in a fine core and a wider, fainter halo. Across the start
    /// of the outline a slice is drawn in two pieces.
    private nonisolated static func light(_ phase: Phase, along shape: S, in accent: Color) -> some View {
        // The fine core as thin as an ordinary rim, the halo a little wider.
        let line = DesignScale.borderWidth
        let rim = shape.inset(by: line / 2)
        let slices = 5
        let step = phase.length / CGFloat(slices)
        return ZStack {
            ForEach(0..<slices, id: \.self) { index in
                let to = phase.head - step * CGFloat(slices - 1 - index)
                let from = to - step
                // Brightest at the head; the tail fades into the rim.
                let strength = Double(index + 1) / Double(slices)
                ForEach([(width: line * 2.5, share: 0.3), (width: line, share: 1.0)], id: \.width) { stroke in
                    let color = accent.opacity(AppStyle.lightRunOpacity * stroke.share * strength)
                    let style = StrokeStyle(lineWidth: stroke.width, lineCap: .butt)
                    if to > 0 {
                        rim.trim(from: max(from, 0), to: to).stroke(color, style: style)
                    }
                    if from < 0 {
                        rim.trim(from: 1 + from, to: min(1 + to, 1)).stroke(color, style: style)
                    }
                }
            }
        }
        .opacity(phase.glow)
    }
}
