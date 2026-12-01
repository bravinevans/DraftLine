import 'package:material_ui/material_ui.dart';

class StudioIntroScreen extends StatefulWidget {
  const StudioIntroScreen({
    super.key,
    required this.onFinish,
  });

  final VoidCallback onFinish;

  @override
  State<StudioIntroScreen> createState() => _StudioIntroScreenState();
}

class _StudioIntroScreenState extends State<StudioIntroScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset(
                          'assets/icon/draftline_icon_c.png',
                          width: 28,
                          height: 28,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'DraftLine',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: widget.onFinish,
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _IntroSlide(
                    tag: 'STANDARD MARGINS • OFFLINE',
                    title: 'Real Screenplay\nFormatting on Phone.',
                    body:
                        'Scene headings, character cues, parentheticals, and dialogue snap to WGA margins automatically—even with mobile data turned off.',
                    preview: _LiveScriptPreviewCard(cs: cs),
                  ),
                  _IntroSlide(
                    tag: 'FAST THUMB WORKFLOW',
                    title: 'Less Tapping.\nMore Pages Written.',
                    body:
                        'Use the INT. / EXT. quick bar, hit Enter to jump straight from Character to Dialogue, or flip on Focus Mode when you just want the page.',
                    preview: _ToolbarPreviewCard(cs: cs),
                  ),
                  _IntroSlide(
                    tag: 'NO PROPRIETARY LOCK-IN',
                    title: 'Export PDF, Fountain,\nor Final Draft (.fdx).',
                    body:
                        'Watch a short ad to export any format for free, or unlock Lifetime Pro once for \$2 to export instantly with zero ads.',
                    preview: _ExportPreviewCard(cs: cs),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                children: [
                  Row(
                    children: List.generate(3, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 6),
                        height: 7,
                        width: active ? 22 : 7,
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFFC6922C)
                              : cs.onSurface.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.primary,
                      foregroundColor: cs.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    icon: Icon(
                      _page == 2 ? Icons.edit_note : Icons.arrow_forward,
                      size: 18,
                    ),
                    label: Text(
                      _page == 2 ? 'Start Writing' : 'Next',
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
}

class _IntroSlide extends StatelessWidget {
  const _IntroSlide({
    required this.tag,
    required this.title,
    required this.body,
    required this.preview,
  });

  final String tag;
  final String title;
  final String body;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 16).clamp(0, double.infinity),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4A843).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: const Color(0xFFC6922C)),
                  ),
                  child: Text(
                    tag,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Color(0xFF9A6B12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.74),
                  ),
                ),
                const SizedBox(height: 18),
                preview,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LiveScriptPreviewCard extends StatelessWidget {
  const _LiveScriptPreviewCard({required this.cs});
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'INT. NIGHT TRAIN - CONTINUOUS',
            style: TextStyle(
              fontFamily: 'CourierPrime',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Sparks fly outside the wet glass. MAYA checks her watch.',
            style: TextStyle(fontFamily: 'CourierPrime', fontSize: 11.5),
          ),
          SizedBox(height: 8),
          Center(
            child: Text(
              'MAYA',
              style: TextStyle(
                fontFamily: 'CourierPrime',
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Two minutes to the border. Keep the cameras rolling.',
              style: TextStyle(fontFamily: 'CourierPrime', fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolbarPreviewCard extends StatelessWidget {
  const _ToolbarPreviewCard({required this.cs});
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    const items = ['SCENE', 'ACTION', 'CHAR', 'PAR', 'DIAL', 'TRANS'];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Wrap(
            spacing: 6,
            children: [
              Chip(
                label: Text(
                  'INT.',
                  style: TextStyle(fontFamily: 'CourierPrime', fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                label: Text(
                  'EXT.',
                  style: TextStyle(fontFamily: 'CourierPrime', fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                label: Text(
                  '- NIGHT',
                  style: TextStyle(fontFamily: 'CourierPrime', fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: items.map((label) {
              final active = label == 'SCENE';
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: active ? cs.primary : cs.surface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: cs.outline),
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: active ? cs.onPrimary : cs.onSurface,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _ExportPreviewCard extends StatelessWidget {
  const _ExportPreviewCard({required this.cs});
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline),
      ),
      child: const Column(
        children: [
          Row(
            children: [
              Icon(Icons.picture_as_pdf_outlined, size: 19),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Hollywood PDF • 12pt Courier Prime • US Letter',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          Divider(height: 16),
          Row(
            children: [
              Icon(Icons.description_outlined, size: 19),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Fountain (.fountain) & Final Draft (.fdx)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
