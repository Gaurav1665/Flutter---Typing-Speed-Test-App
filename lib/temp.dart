import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fl_chart/fl_chart.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String data = await loadWordList();
  WordGenerator.initializeWordList(
    data.split('\n').map((word) => word.trim()).toList(),
  );
  runApp(const MyApp());
}

Future<String> loadWordList() async {
  return await rootBundle.loadString('assets/words.txt');
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Typing Test',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.from(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        textTheme: GoogleFonts.robotoMonoTextTheme(),
      ).copyWith(
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.all(16),
          ),
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
      TestDuration selectedTestDuration = TestDuration.thirty;
  Duration get testDuration => Duration(seconds: selectedTestDuration.seconds);
  static const Duration timerTick = Duration(seconds: 1);
  static const Duration cursorFadeDuration = Duration(milliseconds: 750);

  final TextEditingController textController = TextEditingController();
  final FocusNode textFocusNode = FocusNode();
  late final AnimationController cursorAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  // Settings
  WordListType wordListType = WordListType.top200;

  // Test-specific variables
  late int seed = 0;
  late TypingContext typingContext = TypingContext(seed, wordListType);
  String? timeLeft;
  int? wpm;
  int? rawWpm;
  double? accuracy;
  Timer? timer;
  Timer? cursorResetTimer;
  bool isTestEnabled = true;
  bool isMobile = false;
  bool isHighlighted = false;

  List<int> wpmHistory = [];
  int? currentWPM;

  @override
  void initState() {
    super.initState();
    cursorAnimation.repeat(reverse: true);
    refreshTypingContext();
    
    // Listen to text changes for mobile input
    textController.addListener(_onTextChanged);
    _loadWPMHistory();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Check if we're on mobile
    isMobile = Theme.of(context).platform == TargetPlatform.android || Theme.of(context).platform == TargetPlatform.iOS;
  }

  @override
  void dispose() {
    cursorAnimation.dispose();
    textController.dispose();
    textFocusNode.dispose();
    super.dispose();
  }

  void _loadWPMHistory() async {
    final history = await WPMHistoryManager.getWPMHistory();
    setState(() {
      wpmHistory = history;
    });
  }

  void _onTextChanged() {
    if (!isTestEnabled) return;
    
    String newText = textController.text;
    String currentText = typingContext.enteredText;
    
    if (newText.length > currentText.length) {
      // Characters added
      String addedChars = newText.substring(currentText.length);
      for (String char in addedChars.split('')) {
        if (char == ' ') {
          _onSpacePressed();
        } else {
          _onCharacterInput(char);
        }
      }
    } else if (newText.length < currentText.length) {
      // Characters removed
      int diff = currentText.length - newText.length;
      for (int i = 0; i < diff; i++) {
        _onBackspacePressed();
      }
    }
  }

  void refreshTypingContext() {
    seed = Random().nextInt(1 << 32 - 1);
    typingContext = TypingContext(seed, wordListType);
    textFocusNode.unfocus();
    timer?.cancel();
    timer = null;
    timeLeft = null;
    wpm = null;
    rawWpm = null;
    accuracy = null;
    currentWPM = null; // Reset current WPM
    isTestEnabled = true;
    textController.clear();
  }

  void startTimer() {
    timer = Timer.periodic(timerTick, (timer) => _onTimerUpdate(timer));
    _onTimerUpdate(timer!);
  }

  void _onTimerUpdate(Timer timer) {
    setState(() {
      int timeLeftSeconds = (testDuration - timerTick * timer.tick).inSeconds;
      timeLeft = timeLeftSeconds.toString();
      
      // Calculate current WPM during the test
      if (timer.tick > 0) {
        int elapsedSeconds = timer.tick;
        var metrics = typingContext.getTypingMetrics(elapsedSeconds);
        currentWPM = metrics['wpm'];
      }
      
      if (timeLeftSeconds <= 0) {
        var metrics = typingContext.getTypingMetrics(testDuration.inSeconds);
        wpm = metrics['wpm'];
        rawWpm = metrics['rawWpm'];
        accuracy = metrics['accuracy'];
        timer.cancel();
        this.timer = null;
        timeLeft = null;
        isTestEnabled = false;
        currentWPM = null; // Reset current WPM when test ends
        
        // Save WPM to history
        if (wpm != null && wpm! > 0) {
          _saveWPMResult(wpm!);
        }
      }
    });
  }

  void _saveWPMResult(int wpmResult) async {
    await WPMHistoryManager.addWPMResult(wpmResult);
    _loadWPMHistory();
  }

  void resetCursor() {
    cursorAnimation.value = 1;
    cursorResetTimer?.cancel();
    cursorResetTimer = Timer(cursorFadeDuration, () {
      cursorAnimation.repeat(reverse: true);
    });
  }

  void _onSpacePressed() {
    setState(() {
      typingContext.onSpacePressed();
      resetCursor();
      // Update mobile text field
      textController.text = typingContext.enteredText;
    });
  }

  void _onBackspacePressed() {
    if (typingContext.deleteCharacter()) {
      setState(() {
        resetCursor();
        // Update mobile text field
        textController.text = typingContext.enteredText;
      });
    }
  }

  void _onCtrlBackspacePressed() {
    if (typingContext.deleteFullWord()) {
      setState(() {
        resetCursor();
        // Update mobile text field
        textController.text = typingContext.enteredText;
      });
    }
  }

  void _onCharacterInput(String character) {
    if (timer == null) startTimer();
    setState(() {
      typingContext.onCharacterEntered(character);
      resetCursor();
      // Update mobile text field
      textController.text = typingContext.enteredText;
    });
  }

  void _showSettings() async {
    TestDuration? result = await showDialog<TestDuration>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Settings', style: TextStyle(color: Colors.white),),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Divider(),
              const Text(
                'Test Duration',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white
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
              Divider(),
              SwitchListTile(
                title: Text(
                  'Highlight Text',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.white
                  )
                ),
                value: isHighlighted,
                onChanged: (value) => setState(() { isHighlighted = value; Navigator.of(context).pop(); }),
              ),
              Divider(),
              SwitchListTile(
                title: Text(
                  'Block Backspace',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.white
                  )
                ),
                value: false, 
                onChanged: (value) => value,
              )
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );

    if (result != null && result != selectedTestDuration) {
      setState(() {
        selectedTestDuration = result;
        refreshTypingContext(); // Reset the test with new duration
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isCurrentWordWrong =
        !typingContext.currentWord.startsWith(typingContext.enteredText);
    
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: SingleChildScrollView(
          child: isMobile ? _buildMobileLayout(isCurrentWordWrong) : _buildDesktopLayout(isCurrentWordWrong),
        ),
      ),
    );
  }

  Widget _buildMobileLayout(bool isCurrentWordWrong) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildTitle(_getTitleText()),
              IconButton(
                onPressed: _showSettings, 
                icon: Icon(Icons.settings, color: ThemeColors.yellow,)
              )
            ],
          ),
          const SizedBox(height: 16),
          if (wpm != null || rawWpm != null || accuracy != null) 
            _buildMetrics(),
          
          if (timeLeft != null && currentWPM != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTimerDisplay(),
                _buildCurrentWPMDisplay()
              ],
            ),
          if (timeLeft == null || currentWPM == null)
            Text("",
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: ThemeColors.yellow,
                fontWeight: FontWeight.bold,
              ),
            ),

          GestureDetector(
            child: _buildTypingArea(isCurrentWordWrong),
            onTap: () => textFocusNode.requestFocus(),
          ),
          const SizedBox(height: 30),
          _buildControlButtons(),
          _buildMobileInput(),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout(bool isCurrentWordWrong) {
    return InputListener(
      focusNode: textFocusNode,
      enabled: isTestEnabled,
      onSpacePressed: _onSpacePressed,
      onCtrlBackspacePressed: _onCtrlBackspacePressed,
      onBackspacePressed: _onBackspacePressed,
      onCharacterInput: _onCharacterInput,
      child: Center(
        child: FittedBox(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6, end: 20),
                child: Text(
                  '.' * TypingContext.maxLineLength,
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(color: Colors.transparent),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8.0),
                    child: AnimatedCrossFade(
                      sizeCurve: Curves.easeOutQuad,
                      firstChild: _buildTitle(_getTitleText()),
                      secondChild: _buildTitle(timeLeft ?? ''),
                      duration: const Duration(milliseconds: 300),
                      crossFadeState: timeLeft == null
                          ? CrossFadeState.showFirst
                          : CrossFadeState.showSecond,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (wpm != null || rawWpm != null || accuracy != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8.0),
                      child: _buildMetrics(),
                    ),
                  const SizedBox(height: 24),
                  _buildControlButtons(),
                  const SizedBox(height: 16),
                  _buildTypingArea(isCurrentWordWrong),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getTitleText() {
    if (wpm != null) {
      return 'Test Completed';
    }
    return 'Typing Test';
  }

  Widget _buildMetrics() {
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        if (wpm != null)
          _buildMetricChip('WPM', wpm.toString(), ThemeColors.green),
        if (rawWpm != null)
          _buildMetricChip('Raw', rawWpm.toString(), ThemeColors.yellow),
        if (accuracy != null)
          _buildMetricChip('Acc', '${accuracy!.toStringAsFixed(1)}%', ThemeColors.red),
      ],
    );
  }

  Widget _buildStatChip(String label, String value, Color labelColor, Color valueColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: labelColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: labelColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: labelColor,
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimerDisplay() {
    if (timeLeft == null) return Container();
    
    int currentTimeLeft = int.parse(timeLeft!);
    int totalSeconds = testDuration.inSeconds;
    double timePercentage = currentTimeLeft / totalSeconds;
    
    Color timerColor;
    Color shadowColor;
    
    if (timePercentage > 0.7) {
      timerColor = ThemeColors.green;
      shadowColor = ThemeColors.green.withOpacity(0.3);
    } else if (timePercentage > 0.5) {
      double transitionFactor = (timePercentage - 0.5) / 0.3;
      timerColor = Color.lerp(ThemeColors.yellow, ThemeColors.green, transitionFactor)!;
      shadowColor = timerColor.withOpacity(0.3);
    } else {
      double transitionFactor = timePercentage / 0.5;
      timerColor = Color.lerp(ThemeColors.red, ThemeColors.yellow, transitionFactor)!;
      shadowColor = timerColor.withOpacity(0.5);
    }
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      
      child: TweenAnimationBuilder<double>(
        duration: Duration(milliseconds: timePercentage <= 0.2 ? 500 : 300),
        tween: Tween<double>(
          begin: timePercentage <= 0.2 ? 0.7 : 1.0,
          end: 1.0,
        ),
        curve: timePercentage <= 0.2 ? Curves.elasticOut : Curves.linear,
        builder: (context, scale, child) {
          return Transform.scale(
            scale: timePercentage <= 0.2 ? scale : 1.0,
            child: Text(
              "${timeLeft}s",
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: timerColor,
                shadows: timePercentage <= 0.2 ? [
                  Shadow(
                    color: timerColor.withOpacity(0.5),
                    blurRadius: 4,
                    offset: const Offset(0, 0),
                  ),
                ] : null,
              ),
            ),
          );
        },
      ),
    );
  }
  
  Widget _buildCurrentWPMDisplay() {
    if (currentWPM == null) return Container();
    
    int wpmValue = currentWPM!;
    
    Color wpmColor;
    Color shadowColor;
    
    if (wpmValue < 15) {
      wpmColor = ThemeColors.red;
      shadowColor = ThemeColors.red.withOpacity(0.3);
    } else if (wpmValue < 30) {
      double transitionFactor = (wpmValue - 15) / 15.0;
      wpmColor = Color.lerp(ThemeColors.red, ThemeColors.yellow, transitionFactor)!;
      shadowColor = wpmColor.withOpacity(0.3);
    } else {
      double transitionFactor = ((wpmValue - 30) / 15.0).clamp(0.0, 1.0);
      wpmColor = Color.lerp(ThemeColors.yellow, ThemeColors.green, transitionFactor)!;
      shadowColor = wpmColor.withOpacity(0.4);
    }
    
    bool isHighPerformance = wpmValue >= 50;
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TweenAnimationBuilder<double>(
        duration: Duration(milliseconds: isHighPerformance ? 600 : 400),
        tween: Tween<double>(
          begin: isHighPerformance ? 0.9 : 0.95,
          end: 1.0,
        ),
        curve: isHighPerformance ? Curves.elasticOut : Curves.easeOut,
        builder: (context, scale, child) {
          return Transform.scale(
            scale: scale,
            child: Text(
              '${currentWPM!} WPM',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: wpmColor,
                shadows: [
                  Shadow(
                    color: wpmColor.withOpacity(0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 0),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        '$label: $value',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildControlButtons() {
    return OutlinedButton(
      onPressed: () {
        setState(() {
          refreshTypingContext();
        });
      },
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: ThemeColors.yellow),
        backgroundColor: ThemeColors.yellow.withOpacity(0.1),
      ),
      child: Text(isMobile ? 'Restart' : 'Restart (tab + enter)', style: TextStyle(color: ThemeColors.yellow),),
    );
  }

  Widget _buildMobileInput() {
    return TextField(
      controller: textController,
      focusNode: textFocusNode,
      enabled: isTestEnabled,
      autocorrect: false,
      enableSuggestions: false,
      cursorColor: Colors.transparent,
      decoration: const InputDecoration(
        border: InputBorder.none
      ),
      style: Theme.of(context).textTheme.bodyLarge,
    );
  }

  Widget _buildTypingArea(bool isCurrentWordWrong) {
    return Stack(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: const Interval(0.0, 0.5),
          switchOutCurve: const Interval(0.5, 1.0),
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              alignment: Alignment.topLeft,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            );
          },
          child: Column(
            key: ValueKey(seed),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (typingContext.currentLineIndex > 0) ...{
                buildLine(typingContext.currentLineIndex - 1),
              },
              buildCurrentLine(isCurrentWordWrong),
              buildLineAtOffset(1),
              if (typingContext.currentLineIndex == 0)
                buildLineAtOffset(2),
            ],
          ),
        ),
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: isTestEnabled ? 0 : 1,
            duration: const Duration(milliseconds: 300),
            child: Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SizedBox(
                width: double.maxFinite,
                height: 300,
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Progress',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Theme.of(context).hintColor,),
                        textAlign:TextAlign.start,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: WPMProgressGraph(wpmHistory: wpmHistory),
                    ),
                    if (wpmHistory.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildStatChip('Best: ', wpmHistory.reduce((a, b) => a > b ? a : b).toString(), ThemeColors.green, ThemeColors.green),
                          _buildStatChip('Average: ', (wpmHistory.reduce((a, b) => a + b) / wpmHistory.length).round().toString(), ThemeColors.yellow, ThemeColors.yellow),
                          _buildStatChip('Latest: ', wpmHistory.last.toString(), ThemeColors.white, ThemeColors.white),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Text _buildTitle(String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: ThemeColors.yellow,),
    );
  }

  TextButton _buildTextButton({required TestDuration duration}){
    return TextButton(
      onPressed: ()=>setState(() { selectedTestDuration=duration;refreshTypingContext();Navigator.of(context).pop(); }),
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

  Widget buildLineAtOffset(int offset) {
    final nextLineStart =
        typingContext.getLineStart(typingContext.currentLineIndex + offset);

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, end: 20),
      child: Text(
        typingContext.getLine(nextLineStart),
        style: Theme.of(context)
            .textTheme
            .headlineMedium
            ?.copyWith(color: Theme.of(context).hintColor),
      ),
    );
  }

  Widget buildLine(int lineIndex) {
    print(":::::::::::::::::::::::::::::::::::::::::${isHighlighted}");
    List<TypedWord> typedWords = typingContext.getTypedLine(lineIndex);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, end: 20),
      child: RichText(
        text: TextSpan(
          children: [
            for (TypedWord typedWord in typedWords) ...{
              TextSpan(
                text: typedWord.value,
                style: TextStyle(
                  color: isHighlighted 
                    ? typedWord.isCorrect ? ThemeColors.green : ThemeColors.red
                    : ThemeColors.white,
                ),
              ),
              if (typedWord.trailingHint != null) ...{
                TextSpan(
                  text: typedWord.trailingHint,
                  style: TextStyle(
                    color: isHighlighted ? Colors.red[200] : ThemeColors.white.withOpacity(0.7),
                  ),
                ),
              },
              if (typedWord != typedWords.last)
                TextSpan(
                  text: ' ',
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                  ),
                ),
            },
          ],
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    );
  }

  Widget buildCurrentLine(bool isCurrentWordWrong) {
    final remainingWords = typingContext.getRemainingWords();
    return Stack(
      alignment: Alignment.centerLeft,
      children: <Widget>[
        if (!isMobile) // Only show cursor on desktop
          IntrinsicHeight(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSize(
                  alignment: Alignment.centerLeft,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: RichText(
                    text: TextSpan(
                      children: [
                        for (TypedWord typedWord in typingContext
                            .getTypedLine(typingContext.currentLineIndex)) ...{
                          TextSpan(
                            text: typedWord.value,
                          ),
                          if (typedWord.trailingHint != null) ...{
                            TextSpan(
                              text: typedWord.trailingHint,
                            ),
                          },
                          const TextSpan(
                            text: ' ',
                          ),
                        },
                        TextSpan(
                          text: typingContext.enteredText,
                        ),
                      ],
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(color: Colors.transparent),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: cursorAnimation
                      .drive(CurveTween(curve: Curves.easeInOutQuint)),
                  builder: (context, child) {
                    return Opacity(
                      opacity: cursorAnimation.value,
                      child: child,
                    );
                  },
                  child: Container(
                    width: 4,
                    color: ThemeColors.yellow,
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, end: 20),
          child: RichText(
            text: TextSpan(
              children: [
                for (TypedWord typedWord in typingContext
                    .getTypedLine(typingContext.currentLineIndex)) ...{
                  TextSpan(
                    text: typedWord.value,
                    style: TextStyle(
                      color: isHighlighted
                      ? typedWord.isCorrect ? ThemeColors.green : ThemeColors.red
                      : ThemeColors.white,
                    ),
                  ),
                  if (typedWord.trailingHint != null) ...{
                    TextSpan(
                      text: typedWord.trailingHint,
                      style: TextStyle(
                        color: isHighlighted ? Colors.red[200] : Colors.white.withOpacity(0.7),
                      ),
                    ),
                  },
                  TextSpan(
                    text: ' ',
                    style: TextStyle(
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                },
                TextSpan(
                  text: typingContext.enteredText,
                  style: TextStyle(
                    color: isHighlighted
                      ? isCurrentWordWrong ? ThemeColors.red : ThemeColors.green
                      : isCurrentWordWrong ? ThemeColors.white.withOpacity(0.7) : ThemeColors.white,
                  ),
                ),
                if (remainingWords.isNotEmpty)
                  TextSpan(
                    text: remainingWords.first.substring(
                      min(
                        typingContext.enteredText.length,
                        remainingWords.first.length,
                      ),
                    ),
                    style: TextStyle(
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                if (remainingWords.length > 1)
                  TextSpan(
                    text: ' ${remainingWords.skip(1).join(' ')}',
                    style: TextStyle(
                      color: Theme.of(context).hintColor,
                    ),
                  ),
              ],
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        ),
      ],
    );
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

class TypingContext {
  TypingContext(this.seed, WordListType wordListType)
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
  String _enteredText = '';
  int _totalCharactersTyped = 0;
  int _correctCharactersTyped = 0;

  String get enteredText => _enteredText;
  set enteredText(String value) {
    bool previouslyOvershot = _enteredText.length > currentWord.length;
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
    _enteredText = value;
    if (previouslyOvershot || currentlyOvershot) {
      // If the user has entered a word that is one character off,
      // recalculate remaining words
      lineStarts.removeRange(currentLineIndex + 1, lineStarts.length);
    }
  }

  int get currentLineIndex => _currentLineIndex;

  int _currentLineIndex = 0;
  int _currentWordIndex = 0;

  int get currentWordIndex => _currentWordIndex;

  set currentWordIndex(int value) {
    _currentWordIndex = value;
    int lineStart = getLineStart(currentLineIndex);
    int wordCount = _getWordsInLine(currentLineStart);

    if (currentWordIndex >= lineStart + wordCount) {
      _currentLineIndex++;
    } else if (currentWordIndex < lineStart) {
      _currentLineIndex--;
    }

    if (currentWordIndex + wordBufferLength > lineStarts.length) {
      for (int i = 0; i < wordBufferLength; i++) {
        addWord(wordGenerator.nextWord());
      }
    }
  }

  String get currentWord => words[currentWordIndex];

  List<String> getRemainingWords() {
    int currentLineStart = getLineStart(currentLineIndex);
    assert(
      currentWordIndex >= currentLineStart,
      '$currentWordIndex < $currentLineStart',
    );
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
        charCount += max(currentWord.length, enteredText.length) + 1;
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
    // assert(wordIndex <= currentWordIndex);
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

  /// Deletes the previous word. Returns true if a word was deleted.
  bool deleteFullWord() {
    // Delete whole word
    if (enteredText.isNotEmpty) {
      enteredText = '';
      return true;
    } else {
      // Try to delete previous word.
      String? previousWord = popWord();
      if (previousWord != null) {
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
      // Try to pop previous word in line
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
    _totalCharactersTyped++;
    
    // Check if the character is correct
    if (enteredText.length <= currentWord.length && 
        currentWord[enteredText.length - 1] == character) {
      _correctCharactersTyped++;
    }
  }

  int getLineStart(int lineIndex) {
    if (lineIndex < lineStarts.length) {
      return lineStarts[lineIndex];
    } else {
      // Calculate line start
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
    assert(lineIndex <= currentLineIndex);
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
    // Calculate the number of words typed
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

    // Calculate metrics for completed words
    for (int i = 0; i < currentWordIndex; i++) {
      TypedWord typedWord = getTypedWord(i);
      String correctWord = words[i];
      
      totalWords++;
      totalCharacters += correctWord.length;
      
      if (typedWord.isCorrect) {
        correctWords++;
        correctCharacters += typedWord.value.length;
      } else {
        // Count correct characters in incorrect words
        int minLength = min(typedWord.value.length, correctWord.length);
        for (int j = 0; j < minLength; j++) {
          if (typedWord.value[j] == correctWord[j]) {
            correctCharacters++;
          }
        }
      }
    }

    // Calculate WPM (Words Per Minute) - only correct words
    double wpm = (correctWords / durationInSeconds) * 60;
    
    // Calculate Raw WPM (all characters typed / 5)
    double rawWpm = (_totalCharactersTyped / 5 / durationInSeconds) * 60;
    
    // Calculate accuracy
    double accuracy = totalCharacters > 0 ? (correctCharacters / totalCharacters) * 100 : 0;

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
}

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

class ThemeColors {
  static const Color green = Color(0xFF80FFAE);
  static const Color red = Color(0xFFF1628C);
  static const Color yellow = Color(0xFFFAD000);
  static const Color white = Color(0xFFFFFFFF);
}

class InputListener extends StatelessWidget {
  const InputListener({
    Key? key,
    this.enabled = true,
    this.onSpacePressed,
    this.onBackspacePressed,
    this.onCtrlBackspacePressed,
    this.onCharacterInput,
    required this.focusNode,
    required this.child,
  }) : super(key: key);

  final FocusNode focusNode;
  final VoidCallback? onSpacePressed;
  final VoidCallback? onBackspacePressed;
  final VoidCallback? onCtrlBackspacePressed;
  final void Function(String character)? onCharacterInput;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (enabled) {
          bool isCtrlPressed =
              Theme.of(context).platform == TargetPlatform.macOS
                  ? HardwareKeyboard.instance.isAltPressed
                  : HardwareKeyboard.instance.isControlPressed;
          if (event is KeyUpEvent) {
            return;
          }

          if (isCtrlPressed &&
              event.logicalKey == LogicalKeyboardKey.backspace) {
            onCtrlBackspacePressed?.call();
          }

          // Ignore if this is a modifier key
          if (HardwareKeyboard.instance.isAltPressed ||
              HardwareKeyboard.instance.isControlPressed ||
              HardwareKeyboard.instance.isMetaPressed) {
            return;
          }

          if (event.logicalKey == LogicalKeyboardKey.space) {
            onSpacePressed?.call();
          } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
            onBackspacePressed?.call();
          } else if (event.character != null) {
            onCharacterInput?.call(event.character!);
          }

          focusNode.requestFocus();
        }
      },
      child: child,
    );
  }
}

class WPMHistoryManager {
  static const String _wpmHistoryKey = 'wpm_history';
  static const int _maxHistorySize = 10;

  static Future<List<int>> getWPMHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyStrings = prefs.getStringList(_wpmHistoryKey) ?? [];
    return historyStrings.map((s) => int.parse(s)).toList();
  }

  static Future<void> addWPMResult(int wpm) async {
    final prefs = await SharedPreferences.getInstance();
    List<int> history = await getWPMHistory();
    
    history.add(wpm);
    
    // Keep only last 10 results
    if (history.length > _maxHistorySize) {
      history = history.sublist(history.length - _maxHistorySize);
    }
    
    final historyStrings = history.map((wpm) => wpm.toString()).toList();
    await prefs.setStringList(_wpmHistoryKey, historyStrings);
  }

  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_wpmHistoryKey);
  }
}

// Add this widget for the WPM progress graph
class WPMProgressGraph extends StatelessWidget {
  final List<int> wpmHistory;

  const WPMProgressGraph({Key? key, required this.wpmHistory}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (wpmHistory.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            'Complete a test to see your progress',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).hintColor,
            ),
          ),
        ),
      );
    }

    double maxY = wpmHistory.reduce((a, b) => a > b ? a : b).toDouble();
    double minY = wpmHistory.reduce((a, b) => a < b ? a : b).toDouble();
    
    // Add some padding to the Y axis
    maxY = maxY + (maxY * 0.1);
    minY = (minY - (minY * 0.1)).clamp(0, double.infinity);

    return Container(
      height: 200,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) {
              return FlLine(
                color: Theme.of(context).hintColor.withOpacity(0.2),
                strokeWidth: 1,
              );
            },
          ),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (value, meta) {
                  return Text(
                    '${value.toInt()}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).hintColor,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  int index = value.toInt() + 1;
                  if (index <= wpmHistory.length) {
                    return Text(
                      '$index',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).hintColor,
                      ),
                    );
                  }
                  return const Text('');
                },
              ),
            ),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: false),
          minX: 0,
          maxX: (wpmHistory.length - 1).toDouble(),
          minY: minY,
          maxY: maxY,
          lineBarsData: [
            LineChartBarData(
              spots: wpmHistory.asMap().entries.map((entry) {
                return FlSpot(entry.key.toDouble(), entry.value.toDouble());
              }).toList(),
              isCurved: true,
              gradient: LinearGradient(
                colors: [
                  ThemeColors.green.withOpacity(0.8),
                  ThemeColors.yellow.withOpacity(0.8),
                ],
              ),
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) {
                  return FlDotCirclePainter(
                    radius: 4,
                    color: ThemeColors.green,
                    strokeWidth: 2,
                    strokeColor: Theme.of(context).scaffoldBackgroundColor,
                  );
                },
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [
                    ThemeColors.green.withOpacity(0.1),
                    ThemeColors.yellow.withOpacity(0.1),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// I have a Flutter application that is currently written entirely in the main.dart file. I want to refactor this app to follow the MVC (Model-View-Controller) architecture, and I would like you to break down the code into the appropriate files and components for each part of the MVC pattern. The requirements are as follows:
//   Model: The data logic should be separated from the UI and stored in a model class. Any business logic and state management should reside here.
//   View: The UI should be defined using the latest Material Design components, specifically the M3 (Material You) guidelines, as seen on the Material Design 3 website.
//   Controller: The controller should handle the interaction between the model and view. It should manage state and updates for the UI while keeping the business logic separate from the UI code.
//   The refactor should not affect the current functionality of the application. The app should continue to work as expected, with no regressions or breaking changes.
//   Please ensure GetX state management is used where necessary for binding variables and controllers to views.

// Please generate the following:
//   Split the existing main.dart file into separate files for the Model, View, and Controller.
//   Implement GetX for state management and data binding in the appropriate places.
//   Use M3 material design components where relevant to modernize the UI and follow Material You guidelines.
//   Ensure that the structure remains modular and easy to maintain.




// import 'dart:async';
// import 'dart:math';
// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import '../models/typing_context.dart';
// import '../models/wpm_history_manager.dart';
// import '../utils/enums.dart';
// import '../views/test_result_screen.dart';

// class TypingController extends GetxController {
//   final TextEditingController textController = TextEditingController();
//   final FocusNode textFocusNode = FocusNode();
//   Timer? timer;
//   Timer? cursorResetTimer;

//   final selectedTestDuration = TestDuration.thirty.obs;
//   final isTestEnabled = true.obs;
//   final isMobile = false.obs;
//   final isHighlighted = false.obs;
//   final isBackspaceBlocked = false.obs; // New reactive variable
//   final timeLeft = RxString('');
//   final wpm = RxInt(0);
//   final rawWpm = RxInt(0);
//   final accuracy = RxDouble(0.0);
//   final currentWPM = RxInt(0);
//   final wpmHistory = <int>[].obs;

//   static const Duration timerTick = Duration(seconds: 1);
//   static const Duration cursorFadeDuration = Duration(milliseconds: 750);

//   late TypingContext typingContext;

//   @override
//   void onInit() {
//     super.onInit();
//     textController.addListener(_onTextChanged);
//     typingContext = TypingContext(Random().nextInt(1 << 32 - 1), WordListType.top200);
//     _loadWPMHistory();
//   }

//   @override
//   void onReady() {
//     super.onReady();
//     isMobile.value = GetPlatform.isMobile;
//   }

//   @override
//   void onClose() {
//     textController.dispose();
//     textFocusNode.dispose();
//     timer?.cancel();
//     cursorResetTimer?.cancel();
//     super.onClose();
//   }

//   void _loadWPMHistory() async {
//     final history = await WPMHistoryManager.getWPMHistory();
//     wpmHistory.assignAll(history);
//   }

//   void _onTextChanged() {
//     if (!isTestEnabled.value) return;
//     String newText = textController.text;
//     String currentText = typingContext.enteredText;

//     if (newText.length > currentText.length) {
//       String addedChars = newText.substring(currentText.length);
//       for (String char in addedChars.split('')) {
//         if (char == ' ') {
//           _onSpacePressed();
//         } else {
//           _onCharacterInput(char);
//         }
//       }
//     } else if (newText.length < currentText.length) {
//       if (isBackspaceBlocked.value) {
//         // Revert text to current state if backspace is blocked
//         textController.text = currentText;
//         textController.selection = TextSelection.fromPosition(
//           TextPosition(offset: currentText.length),
//         );
//         return;
//       }
//       int diff = currentText.length - newText.length;
//       for (int i = 0; i < diff; i++) {
//         _onBackspacePressed();
//       }
//     }
//   }

//   void refreshTypingContext() {
//     int newSeed = Random().nextInt(1 << 32 - 1);
//     typingContext.reset(newSeed, typingContext.wordListType);
//     textFocusNode.unfocus();
//     timer?.cancel();
//     timer = null;
//     timeLeft.value = '';
//     wpm.value = 0;
//     rawWpm.value = 0;
//     accuracy.value = 0.0;
//     currentWPM.value = 0;
//     isTestEnabled.value = true;
//     textController.clear();
//     update();
//   }

//   void startTimer() {
//     timer = Timer.periodic(timerTick, (timer) => _onTimerUpdate(timer));
//     _onTimerUpdate(timer!);
//   }

//   void _onTimerUpdate(Timer timer) {
//     int timeLeftSeconds = (Duration(seconds: selectedTestDuration.value.seconds) - timerTick * timer.tick).inSeconds;
//     timeLeft.value = timeLeftSeconds.toString();

//     if (timer.tick > 0) {
//       int elapsedSeconds = timer.tick;
//       var metrics = typingContext.getTypingMetrics(elapsedSeconds);
//       currentWPM.value = metrics['wpm'];
//     }

//     if (timeLeftSeconds <= 0) {
//       var metrics = typingContext.getTypingMetrics(Duration(seconds: selectedTestDuration.value.seconds).inSeconds);
//       wpm.value = metrics['wpm'];
//       rawWpm.value = metrics['rawWpm'];
//       accuracy.value = metrics['accuracy'];
//       timer.cancel();
//       timer = null;
//       timeLeft.value = '';
//       isTestEnabled.value = false;
//       currentWPM.value = 0;
//       if (wpm.value > 0) {
//         _saveWPMResult(wpm.value);
//       }
//       Get.to(() => TestResultScreen(
//             wpm: wpm.value,
//             rawWpm: rawWpm.value,
//             accuracy: accuracy.value,
//             wpmHistory: wpmHistory,
//             duration: selectedTestDuration.value,
//           ));
//     }
//     update();
//   }

//   void _saveWPMResult(int wpmResult) async {
//     await WPMHistoryManager.addWPMResult(wpmResult);
//     _loadWPMHistory();
//   }

//   void resetCursor() {
//     cursorResetTimer?.cancel();
//     cursorResetTimer = Timer(cursorFadeDuration, () {});
//     update();
//   }

//   void _onSpacePressed() {
//     typingContext.onSpacePressed();
//     resetCursor();
//     textController.text = typingContext.enteredText;
//     update();
//   }

//   void _onBackspacePressed() {
//     if (isBackspaceBlocked.value) return;
//     if (typingContext.deleteCharacter()) {
//       resetCursor();
//       textController.text = typingContext.enteredText;
//       update();
//     }
//   }

//   void _onCtrlBackspacePressed() {
//     if (isBackspaceBlocked.value) return;
//     if (typingContext.deleteFullWord()) {
//       resetCursor();
//       textController.text = typingContext.enteredText;
//       update();
//     }
//   }

//   void _onCharacterInput(String character) {
//     if (timer == null) startTimer();
//     typingContext.onCharacterEntered(character);
//     resetCursor();
//     textController.text = typingContext.enteredText;
//     update();
//   }

//   void showSettings(BuildContext context) async {
//     TestDuration? result = await Get.dialog<TestDuration>(
//       AlertDialog(
//         title: Text('Settings', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
//         content: Column(
//           mainAxisSize: MainAxisSize.min,
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             const Divider(),
//             Text(
//               'Test Duration',
//               style: TextStyle(
//                 fontSize: 16,
//                 fontWeight: FontWeight.w500,
//                 color: Theme.of(context).colorScheme.onSurface,
//               ),
//             ),
//             const SizedBox(height: 8),
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//               children: TestDuration.values
//                   .map((duration) => TextButton(
//                         onPressed: () => Get.back(result: duration),
//                         child: Text(
//                           duration.displayText,
//                           style: TextStyle(
//                             color: selectedTestDuration.value == duration
//                                 ? Theme.of(context).colorScheme.primary
//                                 : Theme.of(context).colorScheme.onSurfaceVariant,
//                           ),
//                         ),
//                       ))
//                   .toList(),
//             ),
//             const Divider(),
//             Obx(() => SwitchListTile(
//                   title: Text(
//                     'Highlight Text',
//                     style: TextStyle(
//                       fontSize: 16,
//                       fontWeight: FontWeight.w500,
//                       color: Theme.of(context).colorScheme.onSurface,
//                     ),
//                   ),
//                   value: isHighlighted.value,
//                   onChanged: (value) {
//                     isHighlighted.value = value;
//                     update();
//                   },
//                 )),
//             const Divider(),
//             Obx(() => SwitchListTile(
//                   title: Text(
//                     'Block Backspace',
//                     style: TextStyle(
//                       fontSize: 16,
//                       fontWeight: FontWeight.w500,
//                       color: Theme.of(context).colorScheme.onSurface,
//                     ),
//                   ),
//                   value: isBackspaceBlocked.value,
//                   onChanged: (value) {
//                     isBackspaceBlocked.value = value;
//                     update();
//                   },
//                 )),
//           ],
//         ),
//         actions: [
//           TextButton(
//             onPressed: () => Get.back(),
//             child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
//           ),
//         ],
//       ),
//     );

//     if (result != null && result != selectedTestDuration.value) {
//       selectedTestDuration.value = result;
//       refreshTypingContext();
//     }
//   }
// }