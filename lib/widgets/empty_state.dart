import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A designed zero-data placeholder: icon chip, headline, supporting copy.
///
/// Replaces the old plain italic one-liners so empty views read as part of
/// the design system instead of as an afterthought. [compact] trims the
/// vertical padding for embedded uses (e.g. inside a category summary card).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.headline,
    required this.body,
    this.compact = false,
  });

  final IconData icon;
  final String headline;
  final String body;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 12 : 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.surfaceRaised,
              shape: BoxShape.circle,
              border: Border.all(color: palette.hairline),
            ),
            child: Icon(icon, size: 20, color: palette.textMuted),
          ),
          const SizedBox(height: 10),
          Text(
            headline,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}