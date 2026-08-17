import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum StatCardColor { primary, purple, emerald, rose, amber, teal, brown }

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Widget? valueWidget;
  final String? subValue;
  final IconData icon;
  final StatCardColor color;
  final String? trendValue;
  final bool? trendIsUp;
  final bool centered;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.valueWidget,
    this.subValue,
    required this.icon,
    this.color = StatCardColor.primary,
    this.trendValue,
    this.trendIsUp,
    this.centered = false,
  });

  Color get _colorValue {
    switch (color) {
      case StatCardColor.primary:
        return primaryIndigo;
      case StatCardColor.purple:
        return accentPurple;
      case StatCardColor.emerald:
        return emeraldAccent;
      case StatCardColor.rose:
        return roseAccent;
      case StatCardColor.amber:
        return amberAccent;
      case StatCardColor.teal:
        return tealAccent;
      case StatCardColor.brown:
        return brownAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 180;
        final padding = wide ? 14.0 : 10.0;
        final iconBox = wide ? 40.0 : 32.0;
        final iconSize = wide ? 20.0 : 16.0;
        final labelFont = wide ? 11.0 : 10.0;
        final valueFont = wide ? 16.0 : 13.0;

        return Container(
          padding: EdgeInsets.symmetric(horizontal: padding, vertical: padding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _colorValue.withValues(alpha: 0.3)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _colorValue.withValues(alpha: 0.2),
                _colorValue.withValues(alpha: 0.05),
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: iconBox,
                height: iconBox,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: iconSize, color: _colorValue),
              ),
              SizedBox(height: wide ? 10 : 8),
              SizedBox(
                height: labelFont * 2.3,
                width: double.infinity,
                child: Text(
                  label.toUpperCase(),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: labelFont,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    letterSpacing: 0.3,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
              SizedBox(height: wide ? 8 : 6),
              SizedBox(
                height: valueFont * 1.25,
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: DefaultTextStyle(
                    style: TextStyle(
                      fontSize: valueFont,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      color: Colors.white,
                    ),
                    child: valueWidget ??
                        Text(value, maxLines: 1, textAlign: TextAlign.center),
                  ),
                ),
              ),
              if (subValue != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    subValue!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
