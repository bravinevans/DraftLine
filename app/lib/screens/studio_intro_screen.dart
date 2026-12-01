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
        duration: const Duration(milliseconds: 280),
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
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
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
                    badge: 'TACTILE PAPER & INK STUDIO',
                    title: 'Hollywood Format.\nZero Distractions.',
                    subtitle:
                        'Every scene heading, character cue, parenthetical, and dialogue margin follows strict WGA screenplay standards—offline and instant.',
                    preview: _LiveScriptPreviewCard(cs: cs),
                  ),
                  _IntroSlide(
                    badge: 'BUILT FOR MOBILE SPEED',
                    title: 'Write at the\nSpeed of Thought.',
                    subtitle:
                        'One-tap scene chips, smart Enter transitions, instant undo/redo, and distraction-free Focus Mode keep your thumbs moving.',
                    preview: _ToolbarPreviewCard(cs: cs),
                  ),
                  _IntroSlide(
                    badge: 'READY FOR PRODUCTION',
                    title: 'From First Draft\nto Shooting Script.',
                    subtitle:
                        'Export industry-standard 12pt Courier Prime PDFs, plain-text Fountain files, or Final Draft (.fdx) scripts straight from your phone.',
                    preview: _ExportPreviewCard(cs: cs),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Row(
                children: [
                  Row(
                    children: List.generate(3, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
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
                        vertical: 13,
                      ),
                    ),
                    icon: Icon(
                      _page == 2 ? Icons.edit_note : Icons.arrow_forward,
                      size: 18,
                    ),
                    label: Text(
                      _page == 2 ? 'Enter Studio' : 'Next',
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
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.preview,
  });

  final String badge;
  final String title;
  final String subtitle;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFD4A843).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xFFC6922C)),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: Color(0xFF9A6B12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: cs.onSurface.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 24),
          preview,
        ],
      ),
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
      padding: const EdgeInsets.all(16),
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
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Sparks fly outside the rain-streaked glass. MAYA checks her watch.',
            style: TextStyle(fontFamily: 'CourierPrime', fontSize: 12),
          ),
          SizedBox(height: 10),
          Center(
            child: Text(
              'MAYA',
              style: TextStyle(
                fontFamily: 'CourierPrime',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 28),
            child: Text(
              'Two minutes to the border. Keep the cameras rolling.',
              style: TextStyle(fontFamily: 'CourierPrime', fontSize: 12),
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
      padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 10),
          Row(
            children: items.map((label) {
              final active = label == 'SCENE';
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline),
      ),
      child: const Column(
        children: [
          Row(
            children: [
              Icon(Icons.picture_as_pdf_outlined, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Hollywood PDF • 12pt Courier Prime • US Letter',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          Divider(height: 18),
          Row(
            children: [
              Icon(Icons.description_outlined, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Fountain (.fountain) & Final Draft (.fdx)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
