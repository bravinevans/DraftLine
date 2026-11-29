import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:screenplay_core/screenplay_core.dart';

class ScriptRepository {
  Future<Directory> _scriptsDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/draftline_scripts');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<Screenplay>> loadAll() async {
    final dir = await _scriptsDir();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();

    if (files.isEmpty) {
      final starter = createStarterScript();
      await save(starter);
      return [starter];
    }

    final scripts = <Screenplay>[];
    for (final file in files) {
      try {
        final raw = await file.readAsString();
        scripts.add(Screenplay.fromJsonString(raw));
      } catch (_) {
        // Skip corrupt file safely
      }
    }
    scripts.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return scripts;
  }

  Future<void> save(Screenplay script) async {
    final dir = await _scriptsDir();
    final file = File('${dir.path}/${script.id}.json');
    await file.writeAsString(script.toJsonString());
  }

  Future<void> delete(String id) async {
    final dir = await _scriptsDir();
    final file = File('${dir.path}/$id.json');
    if (await file.exists()) {
      await file.delete();
    }
  }

  Screenplay createBlankScript({String title = 'UNTITLED SCRIPT'}) {
    final now = DateTime.now();
    return Screenplay(
      id: 'scr_${now.microsecondsSinceEpoch}',
      titlePage: TitlePageMeta(
        title: title.trim().isEmpty ? 'UNTITLED SCRIPT' : title.trim().toUpperCase(),
        credit: 'Written by',
        author: '',
        draftDate: _formattedToday(),
      ),
      blocks: const [
        ScriptBlock(
          id: 'blk_1',
          type: BlockType.sceneHeading,
          text: 'INT. ',
          sceneNumber: '1',
        ),
      ],
      updatedAt: now,
    );
  }

  Screenplay createStarterScript() {
    final now = DateTime.now();
    return Screenplay(
      id: 'scr_sample_last_train',
      titlePage: TitlePageMeta(
        title: 'THE LAST TRAIN OUT',
        credit: 'Written by',
        author: 'Bravin Evans',
        draftDate: _formattedToday(),
      ),
      blocks: const [
        ScriptBlock(
          id: 'blk_1',
          type: BlockType.sceneHeading,
          text: 'INT. SUBWAY CAR - NIGHT',
          sceneNumber: '1',
        ),
        ScriptBlock(
          id: 'blk_2',
          type: BlockType.action,
          text:
              'Fluorescent lights flicker overhead. A single passenger, MAYA (30s), clutches a worn leather briefcase. Rain streaks the grimy glass.',
        ),
        ScriptBlock(
          id: 'blk_3',
          type: BlockType.character,
          text: 'MAYA',
        ),
        ScriptBlock(
          id: 'blk_4',
          type: BlockType.parenthetical,
          text: '(checking her watch)',
        ),
        ScriptBlock(
          id: 'blk_5',
          type: BlockType.dialogue,
          text: "If this stops at the next tunnel, we're walking.",
        ),
        ScriptBlock(
          id: 'blk_6',
          type: BlockType.action,
          text:
              'The train screeches to a halt. The doors slide open onto an empty, brightly lit platform.',
        ),
        ScriptBlock(
          id: 'blk_7',
          type: BlockType.character,
          text: 'CONDUCTOR (V.O.)',
        ),
        ScriptBlock(
          id: 'blk_8',
          type: BlockType.dialogue,
          text: 'End of the line. Please take your belongings with you.',
        ),
        ScriptBlock(
          id: 'blk_9',
          type: BlockType.transition,
          text: 'CUT TO:',
        ),
      ],
      sceneMeta: const {
        'blk_1': SceneCard(
          sceneBlockId: 'blk_1',
          sceneNumber: 1,
          heading: 'INT. SUBWAY CAR - NIGHT',
          synopsis: 'Maya realizes the midnight train is stalling between stations.',
          act: 1,
          beatColor: BeatColor.emerald,
          eighths: 3,
        ),
      },
      updatedAt: now,
    );
  }

  static String _formattedToday() {
    final now = DateTime.now();
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[now.month - 1]} ${now.year}';
  }
}
