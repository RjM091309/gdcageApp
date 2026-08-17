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
import '../widgets/skeleton_box.dart';
import '../widgets/stat_card.dart';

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
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: emeraldAccent.withValues(alpha: 0.25),
                    shape: BoxShape.circle),
                child: Icon(Icons.trending_up, size: 18, color: emeraldAccent),
              ),
              const Spacer(),
              Material(
                color: surfaceDarkStart.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  onTap: _showStatisticsDialog,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    child: Text(l10n.statisticsLabel,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _metricBlock(
                  label: l10n.winLossLabel,
                  value: _summary?.winLoss,
                ),
              ),
              Container(
                width: 1,
                height: 48,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: Colors.white.withValues(alpha: 0.15),
              ),
              Expanded(
                child: _metricBlock(
                  label: l10n.ngrLabel,
                  value: _summary?.ngr,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricBlock({required String label, required int? value}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: 15,
                color: Colors.white,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        SizedBox(
          height: 26,
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: _amountText(value, fontSize: 22, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _amountText(int? value,
      {required double fontSize, required Color color}) {
    if (_loadingSummary || value == null) {
      return SkeletonBox(width: fontSize * 4, height: fontSize * 1.1);
    }
    return Text(
      _fmt.format(value),
      maxLines: 1,
      textAlign: TextAlign.center,
      style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1.1,
          color: color),
    );
  }

  Widget _wideStatCard(
      {required IconData icon,
      required Color color,
      required String label,
      required int? value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14,
                        height: 1.2,
                        color: Colors.white,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                SizedBox(
                  height: 22,
                  width: double.infinity,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child:
                          _amountText(value, fontSize: 18, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHighlightCard(),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 700;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 3,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: isDesktop ? 16 : 10,
                crossAxisSpacing: isDesktop ? 16 : 10,
                mainAxisExtent: isDesktop ? 148 : 126,
              ),
              itemBuilder: (context, i) {
                switch (i) {
                  case 0:
                    return StatCard(
                      label: l10n.totalCommissionLabel,
                      value: '',
                      valueWidget: _amountText(_summary?.totalCommission,
                          fontSize: isDesktop ? 16 : 13, color: Colors.white),
                      icon: Icons.account_balance_wallet,
                      color: StatCardColor.amber,
                      centered: true,
                    );
                  case 1:
                    return StatCard(
                      label: l10n.gameCommissionLabel,
                      value: '',
                      valueWidget: _amountText(_summary?.gameCommission,
                          fontSize: isDesktop ? 16 : 13, color: Colors.white),
                      icon: Icons.casino,
                      color: StatCardColor.teal,
                      centered: true,
                    );
                  default:
                    return StatCard(
                      label: l10n.additionalCommissionLabel,
                      value: '',
                      valueWidget: _amountText(_summary?.additionalCommission,
                          fontSize: isDesktop ? 16 : 13, color: Colors.white),
                      icon: Icons.layers,
                      color: StatCardColor.purple,
                      centered: true,
                    );
                }
              },
            );
          },
        ),
        const SizedBox(height: 14),
        _wideStatCard(
            icon: Icons.shield,
            color: roseAccent,
            label: l10n.accumulatedExpenses,
            value: _summary?.expenses),
        const SizedBox(height: 14),
        _wideStatCard(
            icon: Icons.videogame_asset,
            color: primaryIndigo,
            label: l10n.cageRollingLabel,
            value: _summary?.cageRolling),
        const SizedBox(height: 14),
        _wideStatCard(
            icon: Icons.casino,
            color: primaryIndigo,
            label: l10n.casinoRollingLabel,
            value: _summary?.casinoRolling),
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

  static const _monthColumnWidth = 36.0;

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

  Widget _headerCell(String text) => Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(text,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[400])),
        ),
      );

  Widget _monthCell(String month) => SizedBox(
        width: _monthColumnWidth,
        child: Text(month,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
      );

  Widget _valueCell(int value, Color color) {
    String text;
    if (value == 0) {
      text = '0';
    } else if (value.abs() < 1000) {
      // Small non-zero amounts (e.g. ₱450) would round to "0K" and look identical to an
      // actually-zero month — show the exact figure instead of abbreviating.
      text = NumberFormat.decimalPattern().format(value);
    } else {
      text = '${NumberFormat.decimalPattern().format((value / 1000).round())}K';
    }
    return Expanded(
      child: Text(
        text,
        textAlign: TextAlign.end,
        style:
            TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = AppLocaleScope.of(context).locale;
    final year = locale?.languageCode == 'en'
        ? '${DateTime.now().year}'
        : '${DateTime.now().year}년';
    final months = _loading
        ? const <MonthlyStatRow>[]
        : _completeYearMonths(_stats?.months ?? const [], _stats?.year ?? 0);
    return Dialog(
      backgroundColor: surfaceDarkMid,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(year,
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70, size: 22),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Row(
                  children: [
                    const SizedBox(width: _monthColumnWidth),
                    _headerCell(l10n.winLossLabel),
                    _headerCell(l10n.shareLabel),
                    _headerCell(l10n.commissionLabel),
                    _headerCell(l10n.expensesLabel),
                    _headerCell(l10n.ngrLabel),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: Colors.white12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                    itemCount: months.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Colors.white12),
                    itemBuilder: (context, i) {
                      final s = months[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            _monthCell(_monthLabel(s.monthKey, locale)),
                            _valueCell(s.winLoss, amberAccent),
                            _valueCell(s.share, roseAccent),
                            _valueCell(s.commission, roseAccent),
                            _valueCell(s.expenses, amberAccent),
                            _valueCell(s.ngr, Colors.white),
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
