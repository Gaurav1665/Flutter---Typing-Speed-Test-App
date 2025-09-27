import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:typing_test/models/typing_context.dart';
import 'package:typing_test/views/aboutUs.dart';
import '../controllers/typing_controller.dart';
import '../utils/input_listener.dart';
import '../utils/theme_colors.dart';
import 'widgets/typing_area.dart';

class HomePage extends StatelessWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final TypingController controller = Get.put(TypingController());

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Obx(() => _buildMobileLayout(context, controller)),
        ),
      ),
    );
  }

  Widget _buildMobileLayout(BuildContext context, TypingController controller) {
    bool isCurrentWordWrong = !controller.typingContext.currentWord
        .startsWith(controller.typingContext.enteredText);

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildTitle(context, controller),
              Row(
                children: [
                  IconButton(
                    onPressed: () => controller.showSettings(context),
                    icon: Icon(Icons.settings, color: ThemeColors.yellow),
                  ),
                  IconButton(
                    onPressed: () => Get.to(AboutUsScreen()),
                    icon: Icon(Icons.more_horiz, color: ThemeColors.yellow),
                  ),
                ],
              )
            ],
          ),
          const SizedBox(height: 16),
          if (controller.timeLeft.value.isNotEmpty && controller.currentWPM.value != 0)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTimerDisplay(context, controller),
                _buildCurrentWPMDisplay(context, controller),
              ],
            ),
          if (controller.timeLeft.value.isEmpty || controller.currentWPM.value == 0)
            Text(
              "",
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: ThemeColors.yellow,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          GestureDetector(
            child: TypingArea(isCurrentWordWrong: isCurrentWordWrong),
            onTap: () => controller.textFocusNode.requestFocus(),
          ),
          const SizedBox(height: 30),
          _buildControlButtons(context, controller),
          _buildMobileInput(context, controller),
        ],
      ),
    );
  }

  Widget _buildTitle(BuildContext context, TypingController controller) {
    return Text(
      'Typing Test',
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: ThemeColors.yellow,
          ),
    );
  }

  Widget _buildMetrics(BuildContext context, TypingController controller) {
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        if (controller.wpm.value != 0)
          _buildMetricChip(context, 'WPM', controller.wpm.value.toString(), ThemeColors.green),
        if (controller.rawWpm.value != 0)
          _buildMetricChip(context, 'Raw', controller.rawWpm.value.toString(), ThemeColors.yellow),
        if (controller.accuracy.value != 0)
          _buildMetricChip(context, 'Acc', '${controller.accuracy.value.toStringAsFixed(1)}%', ThemeColors.red),
      ],
    );
  }

  Widget _buildMetricChip(BuildContext context, String label, String value, Color color) {
    return Chip(
      label: Text('$label: $value'),
      labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w500,
          ),
      backgroundColor: color.withOpacity(0.1),
      side: BorderSide(color: color.withOpacity(0.3)),
    );
  }

  Widget _buildTimerDisplay(BuildContext context, TypingController controller) {
    if (controller.timeLeft.value.isEmpty) return Container();
    int currentTimeLeft = int.parse(controller.timeLeft.value);
    int totalSeconds = controller.selectedTestDuration.value.seconds;
    double timePercentage = currentTimeLeft / totalSeconds;
    Color timerColor;
    if (timePercentage > 0.7) {
      timerColor = ThemeColors.green;
    } else if (timePercentage > 0.5) {
      timerColor = Color.lerp(ThemeColors.yellow, ThemeColors.green, (timePercentage - 0.5) / 0.3)!;
    } else {
      timerColor = Color.lerp(ThemeColors.red, ThemeColors.yellow, timePercentage / 0.5)!;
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
              "${controller.timeLeft.value}s",
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: timerColor,
                    shadows: timePercentage <= 0.2
                        ? [
                            Shadow(
                              color: timerColor.withOpacity(0.5),
                              blurRadius: 4,
                              offset: const Offset(0, 0),
                            ),
                          ]
                        : null,
                  ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCurrentWPMDisplay(BuildContext context, TypingController controller) {
    if (controller.currentWPM.value == 0) return Container();
    int wpmValue = controller.currentWPM.value;
    Color wpmColor;
    if (wpmValue < 15) {
      wpmColor = ThemeColors.red;
    } else if (wpmValue < 30) {
      wpmColor = Color.lerp(ThemeColors.red, ThemeColors.yellow, (wpmValue - 15) / 15.0)!;
    } else {
      wpmColor = Color.lerp(ThemeColors.yellow, ThemeColors.green, ((wpmValue - 30) / 15.0).clamp(0.0, 1.0))!;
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
              '${controller.currentWPM.value} WPM',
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

  Widget _buildControlButtons(BuildContext context, TypingController controller) {
    return ElevatedButton(
      onPressed: controller.refreshTypingContext,
      style: ElevatedButton.styleFrom(
        foregroundColor: ThemeColors.yellow,
        backgroundColor: ThemeColors.yellow.withOpacity(0.1),
        side: BorderSide(color: ThemeColors.yellow),
      ),
      child: Text(controller.isMobile.value ? 'Restart' : 'Restart (tab + enter)'),
    );
  }

  Widget _buildMobileInput(BuildContext context, TypingController controller) {
    return TextField(
      controller: controller.textController,
      focusNode: controller.textFocusNode,
      enabled: controller.isTestEnabled.value,
      autocorrect: false,
      enableSuggestions: false,
      cursorColor: Colors.transparent,
      decoration: const InputDecoration(border: InputBorder.none),
      style: Theme.of(context).textTheme.bodyLarge,
    );
  }
}