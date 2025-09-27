import 'dart:math';

import 'package:get/get.dart';
import 'word_generator.dart';
import '../utils/enums.dart';

class TypingContext extends GetxController {
  TypingContext(this.seed, this.wordListType)
      : wordGenerator = WordGenerator(seed, wordListType) {
    for (int i = 0; i < wordBufferLength; i++) {
      addWord(wordGenerator.nextWord());
    }
  }

  final WordGenerator wordGenerator;
  final List<String> words = [];
  final Map<int, String> misspelledWords = {};
  final List<int> lineStarts = [];
  static const int maxLineLength = 50;
  static const int maxWordLength = 20;
  static const int wordBufferLength = maxLineLength;
  final int seed;
  final WordListType wordListType;

  final _enteredText = ''.obs;
  final _totalCharactersTyped = 0.obs;
  final _correctCharactersTyped = 0.obs;
  final _currentLineIndex = 0.obs;
  final _currentWordIndex = 0.obs;

  String get enteredText => _enteredText.value;
  set enteredText(String value) {
    bool previouslyOvershot = _enteredText.value.length > currentWord.length;
    bool currentlyOvershot = value.length > currentWord.length;

    if (value.length > maxWordLength) {
      return;
    } else {
      int typedLength = getTypedLine(currentLineIndex)
              .map((w) => w.displayedLength)
              .fold<int>(0, (a, b) => a + b + 1) +
          value.length;
      if (typedLength > maxLineLength) {
        return;
      }
    }
    _enteredText.value = value;
    if (previouslyOvershot || currentlyOvershot) {
      lineStarts.removeRange(currentLineIndex + 1, lineStarts.length);
    }
    update();
  }

  int get currentLineIndex => _currentLineIndex.value;
  int get currentWordIndex => _currentWordIndex.value;

  set currentWordIndex(int value) {
    _currentWordIndex.value = value;
    int lineStart = getLineStart(currentLineIndex);
    int wordCount = _getWordsInLine(lineStart);

    if (currentWordIndex >= lineStart + wordCount) {
      _currentLineIndex.value++;
    } else if (currentWordIndex < lineStart) {
      _currentLineIndex.value--;
    }

    if (currentWordIndex + wordBufferLength > lineStarts.length) {
      for (int i = 0; i < wordBufferLength; i++) {
        addWord(wordGenerator.nextWord());
      }
    }
    update();
  }

  String get currentWord => words[currentWordIndex];

  List<String> getRemainingWords() {
    int currentLineStart = getLineStart(currentLineIndex);
    return words
        .skip(currentLineStart)
        .take(_getWordsInLine(currentLineStart))
        .skip(currentWordIndex - currentLineStart)
        .toList();
  }

  String getLine(int lineStart) {
    return words.skip(lineStart).take(_getWordsInLine(lineStart)).join(' ');
  }

  int get currentLineStart => getLineStart(currentLineIndex);

  int _getWordsInLine(int lineStart) {
    int charCount = -1;
    int wordCount = 0;
    while (charCount <= maxLineLength) {
      if (lineStart >= words.length) {
        break;
      }
      int wordIndex = lineStart + wordCount;
      if (wordIndex == currentWordIndex) {
        charCount += currentWord.length + 1;
      } else {
        charCount += getTypedWord(lineStart + wordCount).displayedLength + 1;
      }
      wordCount++;
    }
    return wordCount - 1;
  }

  String? popWord() {
    if (currentWordIndex > 0) {
      String poppedWord = getTypedWord(currentWordIndex - 1).value;
      currentWordIndex--;
      return poppedWord;
    }
    return null;
  }

  TypedWord getTypedWord(int wordIndex) {
    String correctWord = words[wordIndex];
    String? misspelledWord = misspelledWords[wordIndex];
    if (misspelledWord != null) {
      String hint =
          correctWord.substring(min(correctWord.length, misspelledWord.length));
      return TypedWord.incorrect(misspelledWord, hint);
    } else {
      return TypedWord.correct(correctWord);
    }
  }

  bool deleteFullWord() {
    if (enteredText.isNotEmpty) {
      enteredText = '';
      return true;
    } else {
      String? previousWord = popWord();
      if (previousWord != null) {
        enteredText = previousWord;
        return true;
      }
    }
    return false;
  }

  void onSpacePressed() {
    onWordTyped(enteredText);
  }

  bool deleteCharacter() {
    if (enteredText.isNotEmpty) {
      enteredText = enteredText.substring(0, enteredText.length - 1);
      return true;
    } else {
      String? previousWord = popWord();
      if (previousWord != null) {
        enteredText = previousWord;
        return true;
      }
    }
    return false;
  }

  void onCharacterEntered(String character) {
    enteredText += character;
    _totalCharactersTyped.value++;
    if (enteredText.length <= currentWord.length &&
        currentWord[enteredText.length - 1] == character) {
      _correctCharactersTyped.value++;
    }
    update();
  }

  int getLineStart(int lineIndex) {
    if (lineIndex < lineStarts.length) {
      return lineStarts[lineIndex];
    } else {
      while (lineIndex >= lineStarts.length) {
        if (lineStarts.isEmpty) {
          lineStarts.add(0);
        } else {
          lineStarts.add(lineStarts.last + _getWordsInLine(lineStarts.last));
        }
      }
      return lineStarts[lineIndex];
    }
  }

  List<TypedWord> getTypedLine(int lineIndex) {
    final List<TypedWord> typedWords = [];
    final int lineStart = getLineStart(lineIndex);
    final int lineLength = _getWordsInLine(lineStart);
    for (int i = 0; i < lineLength; i++) {
      if (lineStart + i >= currentWordIndex) {
        break;
      }
      typedWords.add(getTypedWord(lineStart + i));
    }
    return typedWords;
  }

  double getTypedWordCount() {
    int correctCharacterCount = 0;
    int incorrectCharacterCount = 0;
    for (int i = 0; i < currentWordIndex; i++) {
      TypedWord typedWord = getTypedWord(i);
      if (typedWord.isCorrect) {
        correctCharacterCount += typedWord.value.length;
      } else {
        incorrectCharacterCount += typedWord.value.length;
      }
    }
    return (correctCharacterCount + 0.2 * incorrectCharacterCount) / 5;
  }

  Map<String, dynamic> getTypingMetrics(int durationInSeconds) {
    int correctCharacters = 0;
    int totalCharacters = 0;
    int correctWords = 0;
    int totalWords = 0;

    for (int i = 0; i < currentWordIndex; i++) {
      TypedWord typedWord = getTypedWord(i);
      String correctWord = words[i];
      totalWords++;
      totalCharacters += correctWord.length;
      if (typedWord.isCorrect) {
        correctWords++;
        correctCharacters += typedWord.value.length;
      } else {
        int minLength = min(typedWord.value.length, correctWord.length);
        for (int j = 0; j < minLength; j++) {
          if (typedWord.value[j] == correctWord[j]) {
            correctCharacters++;
          }
        }
      }
    }

    double wpm = (correctWords / durationInSeconds) * 60;
    double rawWpm = (_totalCharactersTyped.value / 5 / durationInSeconds) * 60;
    double accuracy =
        totalCharacters > 0 ? (correctCharacters / totalCharacters) * 100 : 0;

    return {
      'wpm': wpm.round(),
      'rawWpm': rawWpm.round(),
      'accuracy': accuracy,
    };
  }

  void addWord(String word) {
    words.add(word);
  }

  void onWordTyped(String word) {
    if (currentWord != word) {
      misspelledWords[currentWordIndex] = word;
    } else {
      misspelledWords.remove(currentWordIndex);
    }
    enteredText = '';
    currentWordIndex++;
  }

  void reset(int newSeed, WordListType newWordListType) {
    words.clear();
    misspelledWords.clear();
    lineStarts.clear();
    _enteredText.value = '';
    _totalCharactersTyped.value = 0;
    _correctCharactersTyped.value = 0;
    _currentLineIndex.value = 0;
    _currentWordIndex.value = 0;
    for (int i = 0; i < wordBufferLength; i++) {
      addWord(wordGenerator.nextWord());
    }
    update();
  }
}

class TypedWord {
  const TypedWord.correct(this.value)
      : trailingHint = null,
        isCorrect = true,
        displayedLength = value.length;
  const TypedWord.incorrect(this.value, this.trailingHint)
      : isCorrect = false,
        displayedLength = value.length + (trailingHint?.length ?? 0);

  final String value;
  final String? trailingHint;
  final bool isCorrect;
  final int displayedLength;
}