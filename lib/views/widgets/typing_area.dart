import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/typing_controller.dart';
import '../../models/typing_context.dart';
import '../../utils/theme_colors.dart';

class TypingAnimationWidget extends StatefulWidget {
  final Widget child;

  const TypingAnimationWidget({Key? key, required this.child}) : super(key: key);

  @override
  _TypingAnimationWidgetState createState() => _TypingAnimationWidgetState();
}

class _TypingAnimationWidgetState extends State<TypingAnimationWidget> with SingleTickerProviderStateMixin {
  late final AnimationController cursorAnimation;

  @override
  void initState() {
    super.initState();
    cursorAnimation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    cursorAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TypingController controller = Get.find();
    return AnimatedBuilder(
      animation: cursorAnimation.drive(CurveTween(curve: Curves.easeInOutQuint)),
      builder: (context, child) {
        return Opacity(
          opacity: controller.isTestEnabled.value ? cursorAnimation.value : 0,
          child: widget.child,
        );
      },
    );
  }
}

class TypingArea extends StatelessWidget {
  final bool isCurrentWordWrong;

  const TypingArea({Key? key, required this.isCurrentWordWrong}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final TypingController controller = Get.find();

    return Obx(() => AnimatedSwitcher(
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
            key: ValueKey(controller.typingContext.seed),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (controller.typingContext.currentLineIndex > 0)
                _buildLine(context, controller, controller.typingContext.currentLineIndex - 1),
              _buildCurrentLine(context, controller, isCurrentWordWrong),
              _buildLineAtOffset(context, controller, 1),
              if (controller.typingContext.currentLineIndex == 0)
                _buildLineAtOffset(context, controller, 2),
            ],
          ),
        ));
  }

  Widget _buildLine(BuildContext context, TypingController controller, int lineIndex) {
    List<TypedWord> typedWords = controller.typingContext.getTypedLine(lineIndex);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, end: 20),
      child: RichText(
        text: TextSpan(
          children: [
            for (TypedWord typedWord in typedWords) ...{
              TextSpan(
                text: typedWord.value,
                style: TextStyle(
                  color: controller.isHighlighted.value
                      ? typedWord.isCorrect
                          ? ThemeColors.green
                          : ThemeColors.red
                      : ThemeColors.white,
                ),
              ),
              if (typedWord.trailingHint != null) ...{
                TextSpan(
                  text: typedWord.trailingHint,
                  style: TextStyle(
                    color: controller.isHighlighted.value
                        ? Colors.red[200]
                        : ThemeColors.white.withOpacity(0.7),
                  ),
                ),
              },
              if (typedWord != typedWords.last)
                TextSpan(
                  text: ' ',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            },
          ],
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    );
  }

  Widget _buildLineAtOffset(BuildContext context, TypingController controller, int offset) {
    final nextLineStart = controller.typingContext.getLineStart(controller.typingContext.currentLineIndex + offset);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, end: 20),
      child: Text(
        controller.typingContext.getLine(nextLineStart),
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }

  Widget _buildCurrentLine(BuildContext context, TypingController controller, bool isCurrentWordWrong) {
    final remainingWords = controller.typingContext.getRemainingWords();
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        if (!controller.isMobile.value)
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
                        for (TypedWord typedWord
                            in controller.typingContext.getTypedLine(controller.typingContext.currentLineIndex)) ...{
                          TextSpan(text: typedWord.value),
                          if (typedWord.trailingHint != null) ...{
                            TextSpan(text: typedWord.trailingHint),
                          },
                          const TextSpan(text: ' '),
                        },
                        TextSpan(text: controller.typingContext.enteredText),
                      ],
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.transparent),
                    ),
                  ),
                ),
                TypingAnimationWidget(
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
                for (TypedWord typedWord
                    in controller.typingContext.getTypedLine(controller.typingContext.currentLineIndex)) ...{
                  TextSpan(
                    text: typedWord.value,
                    style: TextStyle(
                      color: controller.isHighlighted.value
                          ? typedWord.isCorrect
                              ? ThemeColors.green
                              : ThemeColors.red
                          : ThemeColors.white,
                    ),
                  ),
                  if (typedWord.trailingHint != null) ...{
                    TextSpan(
                      text: typedWord.trailingHint,
                      style: TextStyle(
                        color: controller.isHighlighted.value
                            ? Colors.red[200]
                            : ThemeColors.white.withOpacity(0.7),
                      ),
                    ),
                  },
                  TextSpan(
                    text: ' ',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                },
                TextSpan(
                  text: controller.typingContext.enteredText,
                  style: TextStyle(
                    color: controller.isHighlighted.value
                        ? isCurrentWordWrong
                            ? ThemeColors.red
                            : ThemeColors.green
                        : isCurrentWordWrong
                            ? ThemeColors.white.withOpacity(0.7)
                            : ThemeColors.white,
                  ),
                ),
                if (remainingWords.isNotEmpty)
                  TextSpan(
                    text: remainingWords.first.substring(
                      min(
                        controller.typingContext.enteredText.length,
                        remainingWords.first.length,
                      ),
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (remainingWords.length > 1)
                  TextSpan(
                    text: ' ${remainingWords.skip(1).join(' ')}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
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