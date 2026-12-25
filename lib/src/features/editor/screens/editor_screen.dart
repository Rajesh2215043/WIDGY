import 'package:core_theme/core_theme.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/tokens.dart';
import '../../../core/motion/motion.dart';
import '../../gallery/screens/gallery_screen.dart';
import '../../widgets/models/catalog.dart';
import '../../widgets/models/widget_style.dart';
import '../../widgets/providers/widget_providers.dart';
import '../../widgets/widgets/native_preview.dart';
import '../widgets/content_controls.dart';
import '../widgets/controls.dart';
import '../widgets/primary_action.dart';

/// Editing a design before adding it to the home screen.
class DraftEditorScreen extends StatelessWidget {
  const DraftEditorScreen({super.key, required this.design});
  final String design;

  @override
  Widget build(BuildContext context) => _Editor(
    target: DraftTarget(design),
    fixedSize: null,
    heroTag: designHeroTag(design),
  );
}

/// Editing a widget already on the home screen, or choosing the design for
/// one the launcher is placing ([configureDesign] set).
class PlacedEditorScreen extends ConsumerWidget {
  const PlacedEditorScreen({
    super.key,
    required this.widgetId,
    this.configureDesign,
  });
  final int widgetId;
  final String? configureDesign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placed = ref.watch(placedWidgetProvider(widgetId));
    final widget = placed.valueOrNull;
    if (widget == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const _TopBar(title: '', caption: ''),
              Expanded(
                child: Center(
                  child: placed.isLoading
                      ? const CircularProgressIndicator()
                      : const _Gone(),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final catalog = ref.watch(catalogProvider);
    final configuring = configureDesign != null;
    final design = catalog.design(configureDesign ?? widget.design);
    return _Editor(
      target: PlacedTarget(design.id, widgetId, configuring: configuring),
      fixedSize: design.size(widget.size),
      heroTag: configuring ? designHeroTag(design.id) : placedHeroTag(widgetId),
    );
  }
}

class _Gone extends StatelessWidget {
  const _Gone();

  @override
  Widget build(BuildContext context) => AppEmptyState(
    icon: Icons.widgets_outlined,
    title: 'This widget is gone',
    message: 'It is no longer on your home screen.',
    action: VaultButton(
      label: 'Back to designs',
      variant: VaultButtonVariant.secondary,
      isFullWidth: false,
      onPressed: () => context.go('/'),
    ),
  );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({
    required this.target,
    required this.fixedSize,
    required this.heroTag,
  });

  final EditTarget target;
  final SizeInfo? fixedSize;
  final String heroTag;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor>
    with SingleTickerProviderStateMixin {
  late SizeInfo _size =
      widget.fixedSize ??
      ref.read(catalogProvider).design(widget.target.design).sizes.first;

  _EditorTab _tab = _EditorTab.style;

  /// Control sections rise in one after another behind the stage hero.
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void initState() {
    super.initState();
    _enter.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final design = catalog.design(widget.target.design);
    final style = ref.watch(styleProvider(widget.target));
    final theme = Theme.of(context);
    final c = SuiteColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final stage = Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.l),
      child: Column(
        children: [
          Hero(
            tag: widget.heroTag,
            child: Backdrop(
              child: SizedBox(
                height: wide ? 420 : 264,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final aspect = _size.widthDp / _size.heightDp;
                    final width = ((box.maxHeight - 56) * aspect).clamp(
                      80.0,
                      box.maxWidth - 48,
                    );
                    return Center(
                      child: SpringResponse(
                        trigger: style,
                        child: NativePreview(
                          design: design.id,
                          style: style,
                          size: _size,
                          width: width,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (widget.fixedSize == null && design.sizes.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: Gap.m),
              child: SizedBox(
                width: 64.0 * design.sizes.length + 6,
                child: PillSelector(
                  options: {for (final s in design.sizes) s: s.label},
                  selected: _size,
                  onSelected: (s) => setState(() => _size = s),
                ),
              ),
            ),
        ],
      ),
    );
    final tabs = <_EditorTab>[
      _EditorTab.style,
      if (design.elements.isNotEmpty) _EditorTab.elements,
      if (hasContentControls(design.category)) _EditorTab.content,
      if (design.toggles.isNotEmpty || design.motion != null)
        _EditorTab.options,
    ];
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    final motionNote = design.motion == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: Gap.xl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: Gap.s),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(design.motion!, style: theme.textTheme.bodySmall),
                ),
              ],
            ),
          );
    final sections = <Widget>[
      ...switch (tab) {
        _EditorTab.style => [
          _TypeControls(target: widget.target),
          _ColourControls(target: widget.target),
          _SurfaceControls(target: widget.target),
          Padding(
            padding: const EdgeInsets.only(top: Gap.l),
            child: Center(
              child: QuietButton(
                label: 'Reset to design defaults',
                onTap: () =>
                    ref.read(styleProvider(widget.target).notifier).reset(),
              ),
            ),
          ),
        ],
        _EditorTab.elements => [
          _ElementsControls(target: widget.target, design: design),
        ],
        _EditorTab.content => contentControls(design.category),
        _EditorTab.options => [
          ?motionNote,
          if (design.toggles.isNotEmpty)
            _ToggleControls(target: widget.target, toggles: design.toggles),
        ],
      },
    ];
    final controls = ListView(
      key: PageStorageKey(tab),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
      children: [
        for (var i = 0; i < sections.length; i++)
          Entrance(animation: _enter, index: i, child: sections[i]),
      ],
    );
    final action = Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.m, Gap.xl, Gap.m),
      child: PrimaryAction(target: widget.target, size: _size),
    );
    final bar = _TopBar(
      title: design.name,
      caption: catalog.categories
          .firstWhere((c) => c.id == design.category)
          .label
          .toUpperCase(),
    );
    if (wide) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              Expanded(child: Column(children: [bar, stage])),
              Expanded(
                child: Row(
                  children: [
                    _TabRail(
                      tabs: tabs,
                      selected: tab,
                      onSelected: (t) => setState(() => _tab = t),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(child: controls),
                          _ActionBar(child: action),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            bar,
            stage,
            Expanded(child: controls),
            _BottomBar(
              tabs: tabs,
              selected: tab,
              onSelected: (t) => setState(() => _tab = t),
              child: action,
            ),
          ],
        ),
      ),
    );
  }
}

enum _EditorTab {
  style('Style', Icons.tune),
  elements('Elements', Icons.category_outlined),
  content('Content', Icons.edit_note),
  options('Options', Icons.toggle_on_outlined);

  const _EditorTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Wide-screen rail: one vertical tab per section the design uses.
class _TabRail extends StatelessWidget {
  const _TabRail({
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<_EditorTab> tabs;
  final _EditorTab selected;
  final ValueChanged<_EditorTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = SuiteColors.of(context);
    final theme = Theme.of(context);
    return Container(
      width: 92,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: c.hairline)),
      ),
      padding: const EdgeInsets.symmetric(vertical: Gap.m, horizontal: Gap.s),
      child: Column(
        children: [
          for (final tab in tabs)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.xs),
              child: Pressable(
                semanticLabel: tab.label,
                onTap: () => onSelected(tab),
                child: AnimatedContainer(
                  duration: Motion.of(context, Motion.quick),
                  curve: Motion.ease,
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: Gap.s),
                  decoration: BoxDecoration(
                    color: tab == selected
                        ? c.accent.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(Radii.s),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        tab.icon,
                        size: 20,
                        color: tab == selected ? c.accent : c.textSecondary,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: theme.textTheme.labelSmall!.copyWith(
                          color: tab == selected
                              ? c.textPrimary
                              : c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Phone bottom: the primary action stays above the tab bar.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.tabs,
    required this.selected,
    required this.onSelected,
    required this.child,
  });

  final List<_EditorTab> tabs;
  final _EditorTab selected;
  final ValueChanged<_EditorTab> onSelected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = SuiteColors.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.background,
        border: Border(top: BorderSide(color: c.hairline)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.hairline)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 56,
                child: Row(
                  children: [
                    for (final tab in tabs)
                      Expanded(
                        child: Pressable(
                          scale: 0.96,
                          semanticLabel: tab.label,
                          onTap: () => onSelected(tab),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                tab.icon,
                                size: 20,
                                color: tab == selected
                                    ? c.accent
                                    : c.textSecondary,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                tab.label,
                                style: theme.textTheme.labelSmall!.copyWith(
                                  color: tab == selected
                                      ? c.textPrimary
                                      : c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wide-screen bottom: the action sits under the scrolling controls.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = SuiteColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.background,
        border: Border(top: BorderSide(color: c.hairline)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.caption});
  final String title;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = SuiteColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.s, Gap.s, Gap.xl, Gap.m),
      child: Row(
        children: [
          Pressable(
            scale: 0.9,
            semanticLabel: 'Back',
            onTap: () => context.pop(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.border),
              ),
              child: Icon(Icons.arrow_back, size: 20, color: c.textPrimary),
            ),
          ),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleLarge),
                if (caption.isNotEmpty)
                  Text(caption, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleControls extends ConsumerWidget {
  const _ToggleControls({required this.target, required this.toggles});
  final EditTarget target;
  final List<ToggleInfo> toggles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(styleProvider(target));
    final notifier = ref.read(styleProvider(target).notifier);
    return Section(
      title: 'Options',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final t in toggles)
            switch (t) {
              SwitchToggle() => SwitchRow(
                label: t.label,
                value: style.toggles[t.key] as bool? ?? t.defaultValue,
                onChanged: (v) =>
                    notifier.update((s) => s.withToggle(t.key, v)),
              ),
              ChoiceToggle() => Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.s),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.label,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: Gap.s),
                    OptionPicker(
                      options: t.options,
                      selected:
                          style.toggles[t.key] as String? ?? t.defaultValue,
                      onSelected: (v) =>
                          notifier.update((s) => s.withToggle(t.key, v)),
                    ),
                  ],
                ),
              ),
            },
        ],
      ),
    );
  }
}

/// Per-element overrides: every part of a design starts by inheriting the
/// widget style, and one part can be tuned on its own here.
class _ElementsControls extends ConsumerStatefulWidget {
  const _ElementsControls({required this.target, required this.design});
  final EditTarget target;
  final DesignInfo design;

  @override
  ConsumerState<_ElementsControls> createState() => _ElementsControlsState();
}

class _ElementsControlsState extends ConsumerState<_ElementsControls> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(styleProvider(widget.target));
    final notifier = ref.read(styleProvider(widget.target).notifier);
    final catalog = ref.watch(catalogProvider);
    final theme = Theme.of(context);
    final elements = widget.design.elements;
    final id = elements.any((e) => e.id == _selected)
        ? _selected!
        : elements.first.id;
    final element = elements.firstWhere((e) => e.id == id);
    final override = style.element(id);
    final family = catalog.font(override.font ?? style.font);
    final weight = override.weight ?? style.weight;
    final scale = override.scale ?? style.scale;
    final tracking = override.tracking ?? style.tracking;
    final color = override.color ?? style.text;
    final opacity = override.opacity ?? style.opacity;
    void change(ElementStyle Function(ElementStyle) update) =>
        notifier.updateElement(id, update);
    return Section(
      title: 'Elements',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tune one part; everything else keeps following the widget style.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: Gap.m),
          OptionPicker(
            options: {for (final e in elements) e.id: e.label},
            selected: id,
            onSelected: (v) => setState(() => _selected = v),
          ),
          const SizedBox(height: Gap.l),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(element.label, style: theme.textTheme.titleMedium),
                    Text(
                      override.isEmpty
                          ? 'Following the widget style'
                          : 'Custom overrides',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!override.isEmpty)
                QuietButton(
                  label: 'Reset ${element.label.toLowerCase()}',
                  onTap: () => change((_) => const ElementStyle()),
                ),
            ],
          ),
          const SizedBox(height: Gap.m),
          Text('Font', style: theme.textTheme.bodySmall),
          const SizedBox(height: Gap.s),
          OptionPicker<String?>(
            options: {
              null: 'Widget font',
              for (final f in catalog.fonts) f.key: f.label,
            },
            selected: override.font,
            onSelected: (k) => change((x) {
              final weights = catalog.font(k ?? style.font).weights;
              final w = x.weight;
              final snapped = w == null ? null : snapWeight(w, weights);
              return x.copyWith(
                font: k,
                clearFont: k == null,
                weight: snapped,
                clearWeight: snapped == null,
              );
            }),
          ),
          const SizedBox(height: Gap.m),
          LabeledSlider(
            label: 'Weight',
            value: weight.toDouble(),
            min: 100,
            max: 900,
            steps: 8,
            display: '$weight',
            onChanged: (v) => change(
              (x) => x.copyWith(weight: snapWeight(v.round(), family.weights)),
            ),
          ),
          LabeledSlider(
            label: 'Size',
            value: scale,
            min: ElementStyle.minScale,
            max: ElementStyle.maxScale,
            steps: 10,
            display: '${(scale * 100).round()}%',
            onChanged: (v) => change((x) => x.copyWith(scale: v)),
          ),
          LabeledSlider(
            label: 'Spacing',
            value: tracking,
            min: WidgetStyle.minTracking,
            max: WidgetStyle.maxTracking,
            steps: 10,
            display: tracking.toStringAsFixed(2),
            onChanged: (v) => change((x) => x.copyWith(tracking: v)),
          ),
          LabeledSlider(
            label: 'Opacity',
            value: opacity,
            min: 0,
            max: 1,
            steps: 10,
            display: '${(opacity * 100).round()}%',
            onChanged: (v) => change((x) => x.copyWith(opacity: v)),
          ),
          const SizedBox(height: Gap.s),
          Text('Colour', style: theme.textTheme.bodySmall),
          const SizedBox(height: Gap.s),
          SwatchRow(
            colors: swatches,
            selected: color,
            onSelected: (c) => change((x) => x.copyWith(color: c)),
          ),
        ],
      ),
    );
  }
}

class _TypeControls extends ConsumerWidget {
  const _TypeControls({required this.target});
  final EditTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(styleProvider(target));
    final notifier = ref.read(styleProvider(target).notifier);
    final catalog = ref.watch(catalogProvider);
    final family = catalog.font(style.font);
    return Section(
      title: 'Typography',
      child: Column(
        children: [
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              clipBehavior: Clip.none,
              itemCount: catalog.fonts.length,
              separatorBuilder: (_, _) => const SizedBox(width: Gap.s),
              itemBuilder: (context, i) {
                final f = catalog.fonts[i];
                return _FontCard(
                  font: f,
                  weight: snapWeight(style.weight, f.weights),
                  selected: f.key == style.font,
                  onTap: () => notifier.update(
                    (s) => s.copyWith(
                      font: f.key,
                      weight: snapWeight(s.weight, f.weights),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: Gap.m),
          LabeledSlider(
            label: 'Weight',
            value: style.weight.toDouble(),
            min: 100,
            max: 900,
            steps: 8,
            display: '${style.weight}',
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(weight: snapWeight(v.round(), family.weights)),
            ),
          ),
          LabeledSlider(
            label: 'Size',
            value: style.scale,
            min: WidgetStyle.minScale,
            max: WidgetStyle.maxScale,
            steps: 10,
            display: '${(style.scale * 100).round()}%',
            onChanged: (v) => notifier.update((s) => s.copyWith(scale: v)),
          ),
          LabeledSlider(
            label: 'Spacing',
            value: style.tracking,
            min: WidgetStyle.minTracking,
            max: WidgetStyle.maxTracking,
            steps: 10,
            display: style.tracking.toStringAsFixed(2),
            onChanged: (v) => notifier.update((s) => s.copyWith(tracking: v)),
          ),
        ],
      ),
    );
  }
}

/// One family, drawn by the engine in its own face at the current weight.
class _FontCard extends StatelessWidget {
  const _FontCard({
    required this.font,
    required this.weight,
    required this.selected,
    required this.onTap,
  });

  final FontInfo font;
  final int weight;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = SuiteColors.of(context);
    return Pressable(
      semanticLabel: font.label,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.base),
        curve: Motion.ease,
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.l, Gap.s),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(Radii.s),
          border: Border.all(
            color: selected ? c.accent : c.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Specimen(font: font.key, weight: weight, color: c.textPrimary),
            const SizedBox(height: Gap.xs),
            Text(
              font.label.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall!.copyWith(
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Specimen extends ConsumerWidget {
  const _Specimen({
    required this.font,
    required this.weight,
    required this.color,
  });
  final String font;
  final int weight;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final png = ref.watch(
      specimenProvider(SpecimenRequest(font, weight, color.toARGB32())),
    );
    final bytes = png.valueOrNull;
    return SizedBox(
      height: 32,
      child: AnimatedSwitcher(
        duration: Motion.of(context, Motion.base),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        child: bytes == null
            ? const SizedBox(width: 72, key: ValueKey('empty'))
            : Image.memory(
                bytes,
                key: ValueKey('$font/$weight/${color.toARGB32()}'),
                height: 32,
              ),
      ),
    );
  }
}

class _ColourControls extends ConsumerWidget {
  const _ColourControls({required this.target});
  final EditTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(styleProvider(target));
    final notifier = ref.read(styleProvider(target).notifier);
    return Column(
      children: [
        Section(
          title: 'Text',
          child: SwatchRow(
            colors: swatches,
            selected: style.text,
            onSelected: (c) => notifier.update((s) => s.copyWith(text: c)),
          ),
        ),
        Section(
          title: 'Accent',
          child: SwatchRow(
            colors: swatches,
            selected: style.accent,
            onSelected: (c) => notifier.update((s) => s.copyWith(accent: c)),
          ),
        ),
      ],
    );
  }
}

class _SurfaceControls extends ConsumerWidget {
  const _SurfaceControls({required this.target});
  final EditTarget target;

  /// A photo surface starts with a pick; cancelling keeps the current one.
  Future<void> _pickPhoto(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final String? path;
    try {
      path = await ref.read(engineProvider).pickBackground();
    } on PlatformException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not use that photo: ${e.message}')),
      );
      return;
    }
    if (path == null) return;
    ref
        .read(styleProvider(target).notifier)
        .update(
          (s) => s.copyWith(
            background: s.background.copyWith(kind: BgKind.photo, photo: path),
          ),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(styleProvider(target));
    final notifier = ref.read(styleProvider(target).notifier);
    final bg = style.background;
    final theme = Theme.of(context);
    return Section(
      title: 'Surface',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OptionPicker(
            options: {for (final k in BgKind.values) k: k.label},
            selected: bg.kind,
            onSelected: (k) => k == BgKind.photo && bg.photo == null
                ? _pickPhoto(context, ref)
                : notifier.update(
                    (s) => s.copyWith(background: bg.copyWith(kind: k)),
                  ),
          ),
          AnimatedSize(
            duration: Motion.of(context, Motion.base),
            curve: Motion.ease,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (bg.kind == BgKind.photo)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.s),
                    child: QuietButton(
                      label: 'Choose another photo',
                      onTap: () => _pickPhoto(context, ref),
                    ),
                  ),
                if (bg.kind != BgKind.transparent &&
                    bg.kind != BgKind.photo) ...[
                  const SizedBox(height: Gap.l),
                  SwatchRow(
                    colors: swatches,
                    selected: bg.color,
                    onSelected: (c) => notifier.update(
                      (s) => s.copyWith(background: bg.copyWith(color: c)),
                    ),
                  ),
                ],
                if (bg.kind == BgKind.gradient) ...[
                  const SizedBox(height: Gap.m),
                  Text('Blends into', style: theme.textTheme.bodySmall),
                  const SizedBox(height: Gap.s),
                  SwatchRow(
                    colors: swatches,
                    selected: bg.color2,
                    onSelected: (c) => notifier.update(
                      (s) => s.copyWith(background: bg.copyWith(color2: c)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          LabeledSlider(
            label: 'Opacity',
            value: style.opacity,
            min: 0,
            max: 1,
            steps: 10,
            display: '${(style.opacity * 100).round()}%',
            onChanged: (v) => notifier.update((s) => s.copyWith(opacity: v)),
          ),
          LabeledSlider(
            label: 'Corners',
            value: style.radius,
            min: WidgetStyle.minRadius,
            max: WidgetStyle.maxRadius,
            steps: 12,
            display: '${style.radius.round()}',
            onChanged: (v) => notifier.update((s) => s.copyWith(radius: v)),
          ),
          LabeledSlider(
            label: 'Padding',
            value: style.padding,
            min: WidgetStyle.minPadding,
            max: WidgetStyle.maxPadding,
            steps: 10,
            display: '${style.padding.round()}',
            onChanged: (v) => notifier.update((s) => s.copyWith(padding: v)),
          ),
        ],
      ),
    );
  }
}
