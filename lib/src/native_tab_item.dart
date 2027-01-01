import 'package:flutter/material.dart';

/// A tab, or the trailing action, of the native tab bar. Internal; not
/// exported by flutter_adaptive_liquid_glass.dart.
@immutable
class NativeTabItem {
  const NativeTabItem({
    required this.label,
    this.showLabel = true,
    this.symbol,
    required this.icon,
    this.selectedIcon,
    this.badge,
  });

  final String label;
  final bool showLabel;

  /// An SF Symbol for both states, when installed on the user's OS. Keep
  /// both portable glyphs until UIKit has checked the name.
  final String? symbol;
  final IconData icon;
  final IconData? selectedIcon;

  /// `null` shows no badge, an empty string a dot, other text a text badge.
  final String? badge;

  /// Everything whose change recreates the native view; badges update in place.
  int get structuralSignature =>
      Object.hash(label, showLabel, symbol, icon, selectedIcon);
}

NativeTabItem nativeTabItem({
  required String label,
  required IconData icon,
  bool showLabel = true,
  IconData? selectedIcon,
  String? sfSymbol,
  String? badge,
}) => NativeTabItem(
  label: label,
  showLabel: showLabel,
  symbol: sfSymbol == '' ? null : sfSymbol,
  icon: icon,
  selectedIcon: selectedIcon,
  badge: badge,
);
