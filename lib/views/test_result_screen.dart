import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:typing_test/views/aboutUs.dart';
import '../controllers/typing_controller.dart';
import '../utils/enums.dart';
import '../utils/theme_colors.dart';
import 'widgets/wpm_progress_graph.dart';

class TestResultScreen extends StatelessWidget {
  final int wpm;
  final int rawWpm;
  final double accuracy;
  final List<int> wpmHistory;
  final TestDuration duration;

  const TestResultScreen({
    Key? key,
    required this.wpm,
    required this.rawWpm,
    required this.accuracy,
    required this.wpmHistory,
    required this.duration,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final TypingController controller = Get.find();

    return Scaffold(
      body: SafeArea(
        child: WillPopScope(
          child: Padding(
          padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Test Completed',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: ThemeColors.yellow,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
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
                  
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _buildMetricChip(context, 'WPM', wpm.toString(), ThemeColors.green),
                      _buildMetricChip(context, 'Raw', rawWpm.toString(), ThemeColors.yellow),
                      _buildMetricChip(context, 'Acc', '${accuracy.toStringAsFixed(1)}%', ThemeColors.red),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Progress',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 200,
                    child: WPMProgressGraph(wpmHistory: wpmHistory),
                  ),
                  if (wpmHistory.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatChip(
                          context,
                          'Best: ',
                          wpmHistory.reduce((a, b) => a > b ? a : b).toString(),
                          ThemeColors.green,
                        ),
                        _buildStatChip(
                          context,
                          'Average: ',
                          (wpmHistory.reduce((a, b) => a + b) / wpmHistory.length).round().toString(),
                          ThemeColors.yellow,
                        ),
                        _buildStatChip(
                          context,
                          'Latest: ',
                          wpmHistory.last.toString(),
                          ThemeColors.white,
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {
                      controller.refreshTypingContext();
                      Get.back();
                    },
                    style: ElevatedButton.styleFrom(
                      foregroundColor: ThemeColors.yellow,
                      backgroundColor: ThemeColors.yellow.withOpacity(0.1),
                      side: BorderSide(color: ThemeColors.yellow),
                    ),
                    child: const Text('Restart Test'),
                  )
                ],
              ),
            ),
          ), 
          onWillPop: () async => false,
        )
      ),
    );
  }

  Widget _buildMetricChip(BuildContext context, String label, String value, Color color) {
    return Chip(
      label: Text('$label: $value'),
      labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w500,
          ),
      backgroundColor: color.withOpacity(0.1),
      side: BorderSide(color: color.withOpacity(0.3)),
    );
  }

  Widget _buildStatChip(BuildContext context, String label, String value, Color color) {
    return Chip(
      label: Row(
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
      backgroundColor: color.withOpacity(0.1),
      side: BorderSide(color: color.withOpacity(0.3)),
    );
  }
}