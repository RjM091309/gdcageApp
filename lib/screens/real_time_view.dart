import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../generated/app_localizations.dart';
import '../main.dart';
import '../models/dashboard_summary.dart';
import '../models/monthly_statistics.dart';
import '../services/dashboard_summary_service.dart';
import '../services/monthly_statistics_service.dart';
import '../theme/app_theme.dart';
import '../utils/fold_layout.dart';
import '../widgets/skeleton_box.dart';

final _fmt =
    NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 0);

const _monthNamesEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _monthLabel(String monthKey, Locale? locale) {
  final parts = monthKey.split('-');
  if (parts.length < 2) return monthKey;
  final m = int.tryParse(parts[1]);
  if (m == null || m < 1 || m > 12) return monthKey;
  if (locale?.languageCode == 'en') return _monthNamesEn[m - 1];
  return '$m월';
}

class RealTimeView extends StatefulWidget {
  const RealTimeView({super.key, this.onPollTick});

  /// Called every 3s so other polled data (e.g. notifications) stays in sync while this tab is active.
  final VoidCallback? onPollTick;

  @override
  State<RealTimeView> createState() => _RealTimeViewState();
}

class _RealTimeViewState extends State<RealTimeView> {
  Timer? _pollTimer;
  Timer? _summaryTimer;
  DashboardSummary? _summary;
  bool _loadingSummary = true;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      widget.onPollTick?.call();
    });
    _loadSummary();
    _summaryTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _loadSummary();
    });
  }

  Future<void> _loadSummary() async {
    final summary = await DashboardSummaryService.instance.fetchSummary();
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loadingSummary = false;
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _summaryTimer?.cancel();
    super.dispose();
  }

  void _showStatisticsDialog() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => const _StatisticsDialog(),
    );
  }

  Widget _buildHighlightCard() {
    final l10n = AppLocalizations.of(context);
    final folded = FoldLayout.isFoldedCover(context);
    return Container(
      padding: EdgeInsets.fromLTRB(folded ? 12 : 16, folded ? 10 : 12, folded ? 12 : 16, folded ? 10 : 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: emeraldAccent.withValues(alpha: 0.35)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            emeraldAccent.withValues(alpha: 0.22),
            emeraldAccent.withValues(alpha: 0.05)
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Spacer(),
              Material(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  onTap: _showStatisticsDialog,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.bar_chart_rounded, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(l10n.statisticsLabel,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(width: 2),
                        const Icon(Icons.chevron_right, size: 14, color: Colors.white70),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: folded ? 10 : 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: _metricBlock(l10n.winLossLabel, _summary?.winLoss,
                      icon: Icons.trending_up)),
              Container(
                width: 1,
                height: folded ? 52 : 60,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: Colors.white.withValues(alpha: 0.12),
              ),
              Expanded(
                  child: _metricBlock(l10n.ngrLabel, _summary?.ngr,
                      icon: Icons.account_balance_wallet)),
            ],
          ),
        ],
      ),
    );
  }

  Color _signedAmountColor(int? value) {
    if (value == null || value == 0) return Colors.white;
    return value > 0 ? emeraldAccent : roseAccent;
  }

  Widget _metricBlock(String label, int? value, {required IconData icon}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                  color: emeraldAccent.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(9)),
              child: Icon(icon, size: 16, color: emeraldAccent),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.white.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _amountText(
          _summary == null ? null : value,
          fontSize: FoldLayout.isFoldedCover(context) ? 18 : 22,
          color: _signedAmountColor(value),
        ),
      ],
    );
  }

  Widget _amountText(int? value,
      {required double fontSize,
      required Color color,
      Alignment alignment = Alignment.centerLeft}) {
    if (_loadingSummary || value == null) {
      return SkeletonBox(width: fontSize * 4, height: fontSize * 1.1);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(_fmt.format(value),
          maxLines: 1,
          style: TextStyle(
              fontSize: fontSize, fontWeight: FontWeight.bold, color: color)),
    );
  }

  Widget _wideStatCard(
      {required IconData icon,
      required Color color,
      required String label,
      required String subtitle,
      required int? value}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final tight = h.isFinite && h < 110;
        final veryTight = h.isFinite && h < 80;
        final padV = veryTight ? 10.0 : (tight ? 14.0 : 20.0);
        final padH = FoldLayout.isFoldedCover(context) ? 14.0 : 20.0;
        final iconBox = veryTight ? 30.0 : (tight ? 40.0 : 52.0);
        final iconSize = veryTight ? 16.0 : (tight ? 20.0 : 26.0);
        final labelSize = veryTight ? 13.0 : (tight ? 16.0 : 18.0);
        final subtitleSize = veryTight ? 10.0 : (tight ? 11.0 : 12.0);
        final amountSize = veryTight ? 18.0 : (tight ? 23.0 : 30.0);
        return Container(
          padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              top: BorderSide(color: borderColor),
              left: BorderSide(color: borderColor),
              right: BorderSide(color: borderColor),
              bottom: BorderSide(color: color.withValues(alpha: 0.8), width: 3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: iconBox,
                    height: iconBox,
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            color.withValues(alpha: 0.35),
                            color.withValues(alpha: 0.15),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(14)),
                    child: Icon(icon, size: iconSize, color: color),
                  ),
                  SizedBox(width: veryTight ? 8.0 : 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: labelSize,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                height: 1.2)),
                        if (!veryTight) ...[
                          const SizedBox(height: 2),
                          Text(subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: subtitleSize,
                                  color: Colors.white.withValues(alpha: 0.5),
                                  fontWeight: FontWeight.w500)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: _amountText(value,
                    fontSize: amountSize, color: Colors.white),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cards = [
      _wideStatCard(
          icon: Icons.account_balance_wallet,
          color: amberAccent,
          label: l10n.totalCommissionLabel,
          subtitle: l10n.totalCommissionSubtitle,
          value: _summary?.totalCommission),
      _wideStatCard(
          icon: Icons.casino,
          color: tealAccent,
          label: l10n.gameCommissionLabel,
          subtitle: l10n.gameCommissionSubtitle,
          value: _summary?.gameCommission),
      _wideStatCard(
          icon: Icons.layers,
          color: accentPurple,
          label: l10n.additionalCommissionLabel,
          subtitle: l10n.additionalCommissionSubtitle,
          value: _summary?.additionalCommission),
      _wideStatCard(
          icon: Icons.shield,
          color: roseAccent,
          label: l10n.accumulatedExpenses,
          subtitle: l10n.expensesSubtitle,
          value: _summary?.expenses),
      _wideStatCard(
          icon: Icons.videogame_asset,
          color: primaryIndigo,
          label: l10n.cageRollingLabel,
          subtitle: l10n.cageRollingSubtitle,
          value: _summary?.cageRolling),
      _wideStatCard(
          icon: Icons.casino,
          color: primaryIndigo,
          label: l10n.casinoRollingLabel,
          subtitle: l10n.casinoRollingSubtitle,
          value: _summary?.casinoRolling),
    ];

    Widget fill(List<Widget> items) {
      final rows = <Widget>[];
      for (var i = 0; i < items.length; i += 2) {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: 6));
        rows.add(Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ClipRect(child: items[i])),
              const SizedBox(width: 6),
              Expanded(
                child: i + 1 < items.length
                    ? ClipRect(child: items[i + 1])
                    : const SizedBox(),
              ),
            ],
          ),
        ));
      }
      return Column(children: rows);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHighlightCard(),
        const SizedBox(height: 8),
        Expanded(child: fill(cards)),
      ],
    );
  }
}

class _StatisticsDialog extends StatefulWidget {
  const _StatisticsDialog();

  @override
  State<_StatisticsDialog> createState() => _StatisticsDialogState();
}

class _StatisticsDialogState extends State<_StatisticsDialog> {
  MonthlyStatistics? _stats;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stats = await MonthlyStatisticsService.instance.fetchStatistics();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _loading = false;
    });
  }

  static const _monthColumnWidth = 32.0;

  String _compactAmount(int value) {
    if (value == 0) return '0';
    final sign = value < 0 ? '-' : '';
    final abs = value.abs();
    if (abs >= 1000000) {
      final m = abs / 1000000;
      final body = m >= 10 ? m.round().toString() : m.toStringAsFixed(1);
      return '$sign${body}M';
    }
    if (abs >= 1000) {
      final k = abs / 1000;
      final body = k >= 10 ? k.round().toString() : k.toStringAsFixed(1);
      return '$sign${body}K';
    }
    return NumberFormat.decimalPattern().format(value);
  }

  /// Fill Jan–current month (or Jan–Dec for past years) so gaps like July still appear.
  List<MonthlyStatRow> _completeYearMonths(List<MonthlyStatRow> raw, int year) {
    final now = DateTime.now();
    final y = year > 0 ? year : now.year;
    final lastMonth = y == now.year ? now.month : 12;
    final byMonth = <int, MonthlyStatRow>{};
    for (final row in raw) {
      final parts = row.monthKey.split('-');
      final m = parts.length >= 2 ? int.tryParse(parts[1]) : int.tryParse(row.monthKey);
      if (m != null && m >= 1 && m <= 12) byMonth[m] = row;
    }
    return [
      for (var m = lastMonth; m >= 1; m--)
        byMonth[m] ??
            MonthlyStatRow(
              monthKey: '$y-${m.toString().padLeft(2, '0')}',
              programLabel: '',
              winLoss: 0,
              share: 0,
              commission: 0,
              expenses: 0,
              ngr: 0,
            ),
    ];
  }

  Widget _headerCell(String text, {required bool compact}) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: compact ? 9 : 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey[400],
              ),
            ),
          ),
        ),
      );

  Widget _monthCell(String month, {required bool compact}) => SizedBox(
        width: _monthColumnWidth,
        child: Text(
          month,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.bold,
              color: Colors.white),
        ),
      );

  Widget _valueCell(int value, Color color, {required bool compact}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            _compactAmount(value),
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: compact ? 10 : 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = AppLocaleScope.of(context).locale;
    final compact = FoldLayout.isFoldedCover(context);
    final year = locale?.languageCode == 'en'
        ? '${DateTime.now().year}'
        : '${DateTime.now().year}년';
    final months = _loading
        ? const <MonthlyStatRow>[]
        : _completeYearMonths(_stats?.months ?? const [], _stats?.year ?? 0);
    final rowGap = compact ? 8.0 : 14.0;
    return Dialog(
      backgroundColor: surfaceDarkMid,
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 16,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(compact ? 10 : 20, 16, compact ? 10 : 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(year,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(width: _monthColumnWidth),
                  _headerCell(
                      compact && locale?.languageCode == 'en'
                          ? 'W/L'
                          : l10n.winLossLabel,
                      compact: compact),
                  _headerCell(l10n.shareLabel, compact: compact),
                  _headerCell(
                      compact && locale?.languageCode == 'en'
                          ? 'Comm'
                          : l10n.commissionLabel,
                      compact: compact),
                  _headerCell(
                      compact && locale?.languageCode == 'en'
                          ? 'Exp'
                          : l10n.expensesLabel,
                      compact: compact),
                  _headerCell(l10n.ngrLabel, compact: compact),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1, color: Colors.white12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (months.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(l10n.noDataYet,
                        style: TextStyle(color: Colors.grey[500])),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: months.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Colors.white12),
                    itemBuilder: (context, i) {
                      final s = months[i];
                      return Padding(
                        padding: EdgeInsets.symmetric(vertical: rowGap),
                        child: Row(
                          children: [
                            _monthCell(_monthLabel(s.monthKey, locale),
                                compact: compact),
                            _valueCell(s.winLoss, amberAccent, compact: compact),
                            _valueCell(s.share, roseAccent, compact: compact),
                            _valueCell(s.commission, roseAccent, compact: compact),
                            _valueCell(s.expenses, amberAccent, compact: compact),
                            _valueCell(s.ngr, Colors.white, compact: compact),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 4),
              Center(
                child: Icon(Icons.keyboard_double_arrow_down,
                    color: primaryIndigo, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

