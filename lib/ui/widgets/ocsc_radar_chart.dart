import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';

/// 5-axis Radar Chart normalizing OCSC 3 subject gates (`A1`, `A2`, `A3`),
/// pacing fluency, and confidence calibration against the 60% passing benchmark.
class OcscRadarChart extends StatelessWidget {
  const OcscRadarChart({
    super.key,
    required this.state,
    this.overrideByCat,
    this.overrideAccuracy,
  });

  final AppState state;
  final Map<String, double>? overrideByCat;
  final double? overrideAccuracy;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final isDark = k.brightness == Brightness.dark;
    final gridColor = isDark ? Colors.white24 : Colors.grey.withValues(alpha: 0.25);
    final plotColor = k.action;
    final textColor = k.ink;

    final byCat = overrideByCat ?? state.progress.byCategory();
    final a1 = ((byCat['A1'] ?? 0.0) * 100).clamp(0.0, 100.0);
    final a2 = ((byCat['A2'] ?? 0.0) * 100).clamp(0.0, 100.0);
    final a3 = ((byCat['A3'] ?? 0.0) * 100).clamp(0.0, 100.0);

    final flu = state.fluencyReport;
    final speedScore = flu.timedCount == 0
        ? ((overrideAccuracy ?? 0.5) * 100).clamp(0.0, 100.0)
        : (flu.fluentRatio * 100).clamp(0.0, 100.0);

    final cal = state.calibrationReport;
    final calScore = cal.brierScore == null
        ? ((overrideAccuracy ?? 0.5) * 100).clamp(0.0, 100.0)
        : ((1.0 - cal.brierScore!) * 100).clamp(0.0, 100.0);

    final values = [a1, a2, a3, speedScore, calScore];
    const titles = [
      'คิดวิเคราะห์\n(A1)',
      'อังกฤษ\n(A2)',
      'กฎหมาย\n(A3)',
      'ทำทันเวลา\n(<90วิ)',
      'แม่นความ\nมั่นใจ',
    ];

    return Padding(
      // Reserve explicit vertical headroom so fl_chart's outer axis titles
      // never paint above the widget bounds or overlap adjacent text.
      padding: const EdgeInsets.fromLTRB(8, 36, 8, 32),
      child: SizedBox(
        height: 224,
        child: RadarChart(
          RadarChartData(
            radarShape: RadarShape.polygon,
            dataSets: [
              // 60% Passing Threshold polygon
              RadarDataSet(
                dataEntries: List.generate(5, (_) => const RadarEntry(value: 60)),
                fillColor: k.pass.withValues(alpha: 0.07),
                borderColor: k.pass.withValues(alpha: 0.45),
                entryRadius: 0,
                borderWidth: 1.5,
              ),
              // Learner polygon
              RadarDataSet(
                dataEntries: [for (final v in values) RadarEntry(value: v)],
                fillColor: plotColor.withValues(alpha: 0.25),
                borderColor: plotColor,
                entryRadius: 3.5,
                borderWidth: 2.5,
              ),
              // 100% scale reference ceiling
              RadarDataSet(
                dataEntries: List.generate(5, (_) => const RadarEntry(value: 100)),
                fillColor: Colors.transparent,
                borderColor: gridColor,
                entryRadius: 0,
                borderWidth: 1,
              ),
            ],
            radarBackgroundColor: Colors.transparent,
            borderData: FlBorderData(show: false),
            radarBorderData: const BorderSide(color: Colors.transparent),
            titlePositionPercentageOffset: 0.16,
            getTitle: (index, angle) => RadarChartTitle(
              text: '${titles[index]}\n${values[index].round()}%',
              angle: 0,
            ),
            tickCount: 4,
            ticksTextStyle: const TextStyle(color: Colors.transparent),
            gridBorderData: BorderSide(color: gridColor, width: 1),
            titleTextStyle: TextStyle(
              fontFamily: k.fontSans,
              color: textColor,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}
