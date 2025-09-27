enum WordListType {
  top100,
  top200,
  top500,
  top1000,
}

enum TestDuration {
  fifteen(15),
  thirty(30),
  fortyFive(45),
  sixty(60);

  const TestDuration(this.seconds);
  final int seconds;

  String get displayText => '${seconds}s';
}

extension NextWordListType on WordListType {
  WordListType get next {
    switch (this) {
      case WordListType.top100:
        return WordListType.top200;
      case WordListType.top200:
        return WordListType.top500;
      case WordListType.top500:
        return WordListType.top1000;
      case WordListType.top1000:
        return WordListType.top100;
    }
  }

  int get count {
    switch (this) {
      case WordListType.top100:
        return 100;
      case WordListType.top200:
        return 200;
      case WordListType.top500:
        return 500;
      case WordListType.top1000:
        return 1000;
    }
  }
}