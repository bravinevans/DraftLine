import 'screenplay.dart';
import 'script_block.dart';

class CharacterProfile {
  const CharacterProfile({
    required this.name,
    required this.sceneCount,
    required this.dialogueBlockCount,
    required this.wordCount,
    required this.sampleLines,
    required this.sceneHeadings,
  });

  final String name;
  final int sceneCount;
  final int dialogueBlockCount;
  final int wordCount;
  final List<String> sampleLines;
  final List<String> sceneHeadings;
}

class LocationProfile {
  const LocationProfile({
    required this.name,
    required this.sceneCount,
    required this.timeOfDayVariants,
  });

  final String name;
  final int sceneCount;
  final List<String> timeOfDayVariants;
}

class ScriptBible {
  const ScriptBible({
    required this.characters,
    required this.locations,
  });

  final List<CharacterProfile> characters;
  final List<LocationProfile> locations;

  static ScriptBible analyze(Screenplay script) {
    final charScenes = <String, Set<String>>{};
    final charDialogueCount = <String, int>{};
    final charWordCount = <String, int>{};
    final charSamples = <String, List<String>>{};

    final locCount = <String, int>{};
    final locTimes = <String, Set<String>>{};

    var currentScene = 'UNASSIGNED SCENE';
    String? activeSpeaker;

    for (final b in script.blocks) {
      final text = b.text.trim();
      if (text.isEmpty) continue;

      if (b.type == BlockType.sceneHeading) {
        currentScene = text.toUpperCase();
        activeSpeaker = null;

        final parsed = _parseLocationAndTime(currentScene);
        locCount[parsed.$1] = (locCount[parsed.$1] ?? 0) + 1;
        if (parsed.$2.isNotEmpty) {
          locTimes.putIfAbsent(parsed.$1, () => <String>{}).add(parsed.$2);
        }
      } else if (b.type == BlockType.character) {
        final normalized = text
            .toUpperCase()
            .replaceAll(RegExp(r"\s*\((V\.O\.|O\.S\.|O\.C\.|CONT'D)\)\s*$"), '')
            .trim();
        if (normalized.isNotEmpty) {
          activeSpeaker = normalized;
          charScenes.putIfAbsent(normalized, () => <String>{}).add(currentScene);
          charDialogueCount.putIfAbsent(normalized, () => 0);
          charWordCount.putIfAbsent(normalized, () => 0);
          charSamples.putIfAbsent(normalized, () => <String>[]);
        }
      } else if (b.type == BlockType.dialogue && activeSpeaker != null) {
        charDialogueCount[activeSpeaker] =
            (charDialogueCount[activeSpeaker] ?? 0) + 1;
        final words =
            text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
        charWordCount[activeSpeaker] =
            (charWordCount[activeSpeaker] ?? 0) + words;
        final samples = charSamples[activeSpeaker]!;
        if (samples.length < 3) {
          samples.add(text);
        }
      } else if (b.type == BlockType.action || b.type == BlockType.transition) {
        activeSpeaker = null;
      }
    }

    final characters = charDialogueCount.keys.map((name) {
      final scenes = charScenes[name]?.toList() ?? const <String>[];
      return CharacterProfile(
        name: name,
        sceneCount: scenes.length,
        dialogueBlockCount: charDialogueCount[name] ?? 0,
        wordCount: charWordCount[name] ?? 0,
        sampleLines: charSamples[name] ?? const <String>[],
        sceneHeadings: scenes,
      );
    }).toList()
      ..sort((a, b) => b.dialogueBlockCount.compareTo(a.dialogueBlockCount));

    final locations = locCount.keys.map((name) {
      final variants = locTimes[name]?.toList() ?? const <String>[];
      return LocationProfile(
        name: name,
        sceneCount: locCount[name] ?? 0,
        timeOfDayVariants: variants,
      );
    }).toList()
      ..sort((a, b) => b.sceneCount.compareTo(a.sceneCount));

    return ScriptBible(characters: characters, locations: locations);
  }

  static (String, String) _parseLocationAndTime(String heading) {
    var clean = heading
        .replaceFirst(RegExp(r'^(INT\.\/EXT\.|INT\.|EXT\.|I\/E\.)\s*'), '')
        .trim();
    final dashIdx = clean.lastIndexOf(' - ');
    if (dashIdx != -1) {
      final loc = clean.substring(0, dashIdx).trim();
      final time = clean.substring(dashIdx + 3).trim();
      return (loc.isEmpty ? heading : loc, time);
    }
    return (clean.isEmpty ? heading : clean, '');
  }
}
