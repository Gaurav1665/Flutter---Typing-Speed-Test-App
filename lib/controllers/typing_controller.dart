import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:typing_test/utils/theme_colors.dart';
import '../models/typing_context.dart';
import '../models/wpm_history_manager.dart';
import '../utils/enums.dart';
import '../views/test_result_screen.dart';

class TypingController extends GetxController {
  final TextEditingController textController = TextEditingController();
  final FocusNode textFocusNode = FocusNode();
  Timer? timer;
  Timer? cursorResetTimer;

  final selectedTestDuration = TestDuration.thirty.obs;
  final isTestEnabled = true.obs;
  final isMobile = false.obs;
  final isHighlighted = true.obs;
  final isBackspaceBlocked = false.obs;
  final timeLeft = RxString('');
  final wpm = RxInt(0);
  final rawWpm = RxInt(0);
  final accuracy = RxDouble(0.0);
  final currentWPM = RxInt(0);
  final wpmHistory = <int>[].obs;

  static const Duration timerTick = Duration(seconds: 1);
  static const Duration cursorFadeDuration = Duration(milliseconds: 750);

  late TypingContext typingContext;

  @override
  void onInit() {
    super.onInit();
    textController.addListener(_onTextChanged);
    typingContext = TypingContext(Random().nextInt(1 << 32 - 1), WordListType.top200);
    _loadWPMHistory();
  }

  @override
  void onReady() {
    super.onReady();
    isMobile.value = GetPlatform.isMobile;
  }

  @override
  void onClose() {
    textController.dispose();
    textFocusNode.dispose();
    timer?.cancel();
    cursorResetTimer?.cancel();
    super.onClose();
  }

  void _loadWPMHistory() async {
    final history = await WPMHistoryManager.getWPMHistory();
    wpmHistory.assignAll(history);
  }

  void _onTextChanged() {
    if (!isTestEnabled.value) return;
    String newText = textController.text;
    String currentText = typingContext.enteredText;

    if (newText.length > currentText.length) {
      String addedChars = newText.substring(currentText.length);
      for (String char in addedChars.split('')) {
        if (char == ' ') {
          onSpacePressed();
        } else {
          onCharacterInput(char);
        }
      }
    } else if (newText.length < currentText.length) {
      if (isBackspaceBlocked.value) {
        // Revert text to current state if backspace is blocked
        textController.text = currentText;
        textController.selection = TextSelection.fromPosition(
          TextPosition(offset: currentText.length),
        );
        return;
      }
      int diff = currentText.length - newText.length;
      for (int i = 0; i < diff; i++) {
        onBackspacePressed();
      }
    }
  }

  void refreshTypingContext() {
    int newSeed = Random().nextInt(1 << 32 - 1);
    typingContext.reset(newSeed, typingContext.wordListType);
    textFocusNode.unfocus();
    timer?.cancel();
    timer = null;
    timeLeft.value = '';
    wpm.value = 0;
    rawWpm.value = 0;
    accuracy.value = 0.0;
    currentWPM.value = 0;
    isTestEnabled.value = true;
    textController.clear();
    update();
  }

  void startTimer() {
    timer = Timer.periodic(timerTick, (timer) => _onTimerUpdate(timer));
    _onTimerUpdate(timer!);
  }

  void _onTimerUpdate(Timer timer) {
    int timeLeftSeconds = (Duration(seconds: selectedTestDuration.value.seconds) - timerTick * timer.tick).inSeconds;
    timeLeft.value = timeLeftSeconds.toString();

    if (timer.tick > 0) {
      int elapsedSeconds = timer.tick;
      var metrics = typingContext.getTypingMetrics(elapsedSeconds);
      currentWPM.value = metrics['wpm'];
    }

    if (timeLeftSeconds <= 0) {
      var metrics = typingContext.getTypingMetrics(Duration(seconds: selectedTestDuration.value.seconds).inSeconds);
      wpm.value = metrics['wpm'];
      rawWpm.value = metrics['rawWpm'];
      accuracy.value = metrics['accuracy'];
      timer.cancel();
      timer = Timer(Duration(seconds: 0), () {  },);
      timeLeft.value = '';
      isTestEnabled.value = false;
      currentWPM.value = 0;
      if (wpm.value > 0) {
        _saveWPMResult(wpm.value);
      }
      Get.to(() => TestResultScreen(
            wpm: wpm.value,
            rawWpm: rawWpm.value,
            accuracy: accuracy.value,
            wpmHistory: wpmHistory,
            duration: selectedTestDuration.value,
          ));
    }
    update();
  }

  void _saveWPMResult(int wpmResult) async {
    await WPMHistoryManager.addWPMResult(wpmResult);
    _loadWPMHistory();
  }

  void resetCursor() {
    cursorResetTimer?.cancel();
    cursorResetTimer = Timer(cursorFadeDuration, () {});
    update();
  }

  void onSpacePressed() {
    typingContext.onSpacePressed();
    resetCursor();
    textController.text = typingContext.enteredText;
    update();
  }

  void onBackspacePressed() {
    if (isBackspaceBlocked.value) return;
    if (typingContext.deleteCharacter()) {
      resetCursor();
      textController.text = typingContext.enteredText;
      update();
    }
  }

  void onCtrlBackspacePressed() {
    if (isBackspaceBlocked.value) return;
    if (typingContext.deleteFullWord()) {
      resetCursor();
      textController.text = typingContext.enteredText;
      update();
    }
  }

  void onCharacterInput(String character) {
    if (timer == null) startTimer();
    typingContext.onCharacterEntered(character);
    resetCursor();
    textController.text = typingContext.enteredText;
    update();
  }

  void showSettings(BuildContext context) async {
    TestDuration? result = await Get.dialog<TestDuration>(
      AlertDialog(
        title: Text('Settings', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Text(
              'Test Duration',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildTextButton(duration: TestDuration.fifteen),
                  _buildTextButton(duration: TestDuration.thirty),
                  _buildTextButton(duration: TestDuration.fortyFive),
                  _buildTextButton(duration: TestDuration.sixty)
                ],
              ),
            const Divider(),
            Obx(() => SwitchListTile(
                  title: Text(
                    'Highlight Text',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  value: isHighlighted.value,
                  onChanged: (value) {
                    isHighlighted.value = value;
                  },
                )),
            const Divider(),
            Obx(() => SwitchListTile(
              title: Text(
                'Block Backspace',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              value: isBackspaceBlocked.value,
              onChanged: (value) {
                isBackspaceBlocked.value = value;
                update();
              },
            )),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          ),
        ],
      ),
    );

    if (result != null && result != selectedTestDuration.value) {
      selectedTestDuration.value = result;
      refreshTypingContext();
    }
  }

  TextButton _buildTextButton({required TestDuration duration}){
    return TextButton(
      onPressed: () { selectedTestDuration.value = duration; refreshTypingContext(); Get.back(); },
      style: TextButton.styleFrom(
        padding: EdgeInsets.all(0),
        minimumSize: Size(40, 30)
      ), 
      child: Text(
        duration.displayText, 
        style: TextStyle(
          color: selectedTestDuration==duration ? ThemeColors.green : ThemeColors.yellow,
        ),
      ),
    );
  }
}