import 'dart:math';
import '../utils/enums.dart';

class WordGenerator {
  WordGenerator(this.seed, WordListType wordListType)
      : random = Random(seed),
        modulo = wordListType.count;

  final int seed;
  final Random random;
  final int modulo;

  static List<String> _words = [];

  static void initializeWordList(List<String> words) {
    WordGenerator._words = List.from(words);
  }

  String nextWord() {
    final index = random.nextInt(modulo);
    return WordGenerator._words[index];
  }
}