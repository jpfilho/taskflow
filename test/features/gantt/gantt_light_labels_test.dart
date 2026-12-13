import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/gantt_chart.dart';

void main() {
  group('resolveGanttBarTextColor (UI-ATIV-003 — Tema Claro)', () {
    test('1. fallback cinza #BDBDBD, subtarefa clara e barra translúcida usam preto legível no Claro', () {
      final fallbackGray = Colors.grey[400]!; // #BDBDBD
      final lightenedSubtask = Color.lerp(
        const Color(0xFF2563EB),
        Colors.white,
        0.4,
      )!;
      const translucentBar = Color(0x401E3A5F);

      expect(
        calculateGanttBarContrastRatio(Colors.white, fallbackGray),
        lessThan(4.5),
      );

      final resolvedGray = resolveGanttBarTextColor(
        backgroundColor: fallbackGray,
        configuredTextColor: Colors.white,
        activeTheme: AppTheme.light,
        surfaceColor: Colors.white,
      );
      expect(resolvedGray, Colors.black);
      expect(
        calculateGanttBarContrastRatio(resolvedGray, fallbackGray),
        greaterThanOrEqualTo(4.5),
      );

      final resolvedSubtask = resolveGanttBarTextColor(
        backgroundColor: lightenedSubtask,
        configuredTextColor: Colors.white,
        activeTheme: AppTheme.light,
        surfaceColor: Colors.white,
      );
      expect(resolvedSubtask, Colors.black);
      expect(
        calculateGanttBarContrastRatio(resolvedSubtask, lightenedSubtask),
        greaterThanOrEqualTo(4.5),
      );

      final resolvedTranslucentOnLight = resolveGanttBarTextColor(
        backgroundColor: translucentBar,
        configuredTextColor: Colors.white,
        activeTheme: AppTheme.light,
        surfaceColor: Colors.white,
      );
      expect(resolvedTranslucentOnLight, Colors.black);
      expect(
        calculateGanttBarContrastRatio(
          resolvedTranslucentOnLight,
          translucentBar,
          baseSurface: Colors.white,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('2. cor configurada legível (>= 4,5:1) e barra escura são preservadas no Claro', () {
      const fallbackGray = Color(0xFFBDBDBD);
      const readableNavy = Color(0xFF1E3A5F);
      const darkBar = Color(0xFF1E3A5F);
      const lowContrastDarkText = Color(0xFF111827);

      expect(
        calculateGanttBarContrastRatio(readableNavy, fallbackGray),
        greaterThanOrEqualTo(4.5),
      );

      final preservedConfigured = resolveGanttBarTextColor(
        backgroundColor: fallbackGray,
        configuredTextColor: readableNavy,
        activeTheme: AppTheme.light,
        surfaceColor: Colors.white,
      );
      expect(preservedConfigured, readableNavy);

      final preservedWhiteOnDark = resolveGanttBarTextColor(
        backgroundColor: darkBar,
        configuredTextColor: Colors.white,
        activeTheme: AppTheme.light,
        surfaceColor: Colors.white,
      );
      expect(preservedWhiteOnDark, Colors.white);

      final correctedDarkOnDark = resolveGanttBarTextColor(
        backgroundColor: darkBar,
        configuredTextColor: lowContrastDarkText,
        activeTheme: AppTheme.light,
        surfaceColor: Colors.white,
      );
      expect(correctedDarkOnDark, Colors.white);
      expect(
        calculateGanttBarContrastRatio(correctedDarkOnDark, darkBar),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('3. fallback barrado fora do tema Claro (Escuro, AXIA e tema ausente)', () {
      const fallbackGray = Color(0xFFBDBDBD);
      final lightenedSubtask = Color.lerp(
        const Color(0xFF2563EB),
        Colors.white,
        0.4,
      )!;

      expect(
        resolveGanttBarTextColor(
          backgroundColor: fallbackGray,
          configuredTextColor: Colors.white,
          activeTheme: AppTheme.dark,
        ),
        Colors.white,
      );
      expect(
        resolveGanttBarTextColor(
          backgroundColor: fallbackGray,
          configuredTextColor: Colors.white,
          activeTheme: AppTheme.axia,
        ),
        Colors.white,
      );
      expect(
        resolveGanttBarTextColor(
          backgroundColor: lightenedSubtask,
          configuredTextColor: Colors.white,
          activeTheme: AppTheme.axia,
        ),
        Colors.white,
      );
      expect(
        resolveGanttBarTextColor(
          backgroundColor: fallbackGray,
          configuredTextColor: Colors.white,
          activeTheme: null,
        ),
        Colors.white,
      );
    });

    test('4. conflitos de executor e de frota preservam comportamento atual no Claro', () {
      const fallbackGray = Color(0xFFBDBDBD);
      const customText = Color(0xFF1E3A5F);

      expect(
        resolveGanttBarTextColor(
          backgroundColor: fallbackGray,
          configuredTextColor: Colors.white,
          activeTheme: AppTheme.light,
          surfaceColor: Colors.white,
          hasExecutorConflict: true,
        ),
        Colors.white,
      );
      expect(
        resolveGanttBarTextColor(
          backgroundColor: fallbackGray,
          configuredTextColor: customText,
          activeTheme: AppTheme.light,
          surfaceColor: Colors.white,
          hasFleetConflict: true,
        ),
        Colors.white,
      );
    });

    test('5. estado de arraste preserva comportamento atual no Claro', () {
      const fallbackGray = Color(0xFFBDBDBD);

      expect(
        resolveGanttBarTextColor(
          backgroundColor: fallbackGray,
          configuredTextColor: Colors.white,
          activeTheme: AppTheme.light,
          surfaceColor: Colors.white,
          isDragging: true,
        ),
        Colors.white,
      );
      expect(
        resolveGanttBarTextColor(
          backgroundColor: fallbackGray,
          configuredTextColor: const Color(0xFF1E3A5F),
          activeTheme: AppTheme.light,
          surfaceColor: Colors.white,
          hasFleetConflict: true,
          isDragging: true,
        ),
        Colors.white,
      );
    });
  });
}
