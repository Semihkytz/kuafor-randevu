import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── Brand ──────────────────────────────────────────────
  static const Color primary = Color(0xFFC9A96E);    // Gold
  static const Color primaryDark = Color(0xFFA07840); // Dark Gold
  static const Color accent = Color(0xFFD4AF6A);      // Light Gold

  // ── Background ─────────────────────────────────────────
  static const Color bgDark = Color(0xFF0D0D0D);      // Near black
  static const Color bgCard = Color(0xFF1A1A1A);      // Card
  static const Color bgCardLight = Color(0xFF242424); // Elevated card
  static const Color bgSheet = Color(0xFF181818);     // Bottom sheet

  // ── Text ───────────────────────────────────────────────
  static const Color textPrimary = Color(0xFFF5F5F5);
  static const Color textSecondary = Color(0xFFAAAAAA);
  static const Color textMuted = Color(0xFF666666);

  // ── Status ─────────────────────────────────────────────
  static const Color statusPending = Color(0xFFFFA726);   // Orange
  static const Color statusConfirmed = Color(0xFF42A5F5); // Blue
  static const Color statusCompleted = Color(0xFF66BB6A); // Green
  static const Color statusCancelled = Color(0xFFEF5350); // Red

  // ── Misc ───────────────────────────────────────────────
  static const Color divider = Color(0xFF2C2C2C);
  static const Color slotAvailable = Color(0xFF1E3A2F);
  static const Color slotUnavailable = Color(0xFF2C1A1A);
  static const Color slotSelected = Color(0xFFC9A96E);

  // ── Role badges ────────────────────────────────────────
  static const Color masterBadge = Color(0xFFC9A96E);
  static const Color apprenticeBadge = Color(0xFF42A5F5);

  static Color statusColor(String status) {
    switch (status) {
      case 'pending': return statusPending;
      case 'confirmed': return statusConfirmed;
      case 'completed': return statusCompleted;
      case 'cancelled': return statusCancelled;
      default: return textMuted;
    }
  }
}
