import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../generated/app_localizations.dart';
import '../models/dashboard_statement.dart';
import '../services/dashboard_statement_service.dart';
import '../theme/app_theme.dart';

final _fmt = NumberFormat.decimalPattern('en_US');

enum _WeeklyTab { main, anticipated }

enum _RowEmphasis { normal, total, grand }

class _StatementRow {
  final String label;
  final String value;
  final bool negative;
  final _RowEmphasis emphasis;
  final Color? labelColor;
  final Color? valueColor;

  const _StatementRow(this.label, this.value,
      {this.negative = false,
      this.emphasis = _RowEmphasis.normal,
      this.labelColor,
      this.valueColor});
}

class _StatementSection {
  final String? title;
  final Color? titleColor;
  final List<_StatementRow> rows;

  const _StatementSection({this.title, this.titleColor, required this.rows});
}

/// Natural-sign display: negative values shown in parens/red, matching the web dashboard's fmtAmt().
_StatementRow _amtRow(String label, int value,
    {_RowEmphasis emphasis = _RowEmphasis.normal, Color? labelColor, Color? valueColor}) {
  final isNeg = value < 0;
  final text = isNeg ? '(${_fmt.format(value.abs())})' : _fmt.format(value);
  return _StatementRow(label, text,
      negative: isNeg, emphasis: emphasis, labelColor: labelColor, valueColor: valueColor);
}

/// Liability display: always shown in parens/red unless exactly zero, matching the web
/// dashboard's fmtNeg() — Credit/Expenses/Commission etc. are amounts owed, so the sign of the
/// stored value doesn't matter, only whether there's a balance at all.
_StatementRow _negRow(String label, int value, {_RowEmphasis emphasis = _RowEmphasis.normal}) {
  if (value == 0) return _StatementRow(label, '0', emphasis: emphasis);
  return _StatementRow(label, '(${_fmt.format(value.abs())})', negative: true, emphasis: emphasis);
}

List<_StatementSection> _buildSections(DashboardStatement s, AppLocalizations l10n) {
  return [
    _StatementSection(rows: [
      _amtRow(l10n.availableAmountLabel, s.mainAvailableAmount,
          labelColor: amberAccent, valueColor: amberAccent),
      _amtRow(l10n.companyLabel, s.company),
    ]),
    _StatementSection(title: l10n.liabilitiesLabel, rows: [
      _negRow(l10n.creditLabel, s.credit),
      _negRow(l10n.expensesLabel, s.expenses),
      _negRow(l10n.lossAmountLabel, s.lossAmount),
    ]),
    _StatementSection(title: l10n.settlementLabel, rows: [
      _negRow(l10n.commissionLabel, s.commission),
      _negRow(l10n.additionalLabel, s.additionalCommission),
    ]),
    _StatementSection(
      title: l10n.addChargeLabel,
      rows: [
        for (final cat in s.serviceCategories) _amtRow(cat.label, cat.balance),
      ],
    ),
    _StatementSection(
        title: l10n.etcTipLabel, rows: [_amtRow(l10n.tipBalanceLabel, s.tipBalance)]),
    _StatementSection(
        title: l10n.depositOfGuestsLabel, rows: [_amtRow(l10n.lineLabel, s.guestLine)]),
  ];
}

/// Anticipated Profit — same Casino/Company breakdown and formula as the web dashboard's
/// "Anticipated Profit" card (views/dashboard.ejs): W/L * rate% = W/L Settlement, minus SOA
/// gives the Casino total; Company total is Expenses + Loss + Commission + Add Charge; the
/// Grand Total is Casino total minus Company total.
List<_StatementSection> _buildAnticipatedSections(DashboardStatement s, AppLocalizations l10n) {
  return [
    _StatementSection(title: l10n.anticipatedCasinoLabel, rows: [
      _amtRow(l10n.wlLabel, s.winLoss),
      _StatementRow(l10n.wlRateLabel, '${s.wlRatePct.toStringAsFixed(2)}%'),
      _amtRow(l10n.wlSettlementLabel, s.wlSettlement),
      _negRow(l10n.soaLabel, s.soa),
      _amtRow(l10n.total, s.casinoTotal, emphasis: _RowEmphasis.total),
    ]),
    _StatementSection(title: l10n.anticipatedCompanyLabel, titleColor: amberAccent, rows: [
      _negRow(l10n.expensesLabel, s.expenses),
      _negRow(l10n.lossAmountLabel, s.lossAmount),
      _negRow(l10n.settlementComLabel, s.commission),
      _negRow(l10n.settlementAddiLabel, s.additionalCommission),
      for (final cat in s.serviceCategories) _amtRow(cat.label, cat.balance),
      _negRow(l10n.total, s.companyExpenseTotal, emphasis: _RowEmphasis.total),
      _amtRow(l10n.grandTotalLabel, s.grandTotal, emphasis: _RowEmphasis.grand),
    ]),
  ];
}

class DailySettlementView extends StatefulWidget {
  const DailySettlementView({super.key});

  @override
  State<DailySettlementView> createState() => _DailySettlementViewState();
}

class _DailySettlementViewState extends State<DailySettlementView> {
  DashboardStatement? _statement;
  bool _loading = true;
  _WeeklyTab _tab = _WeeklyTab.main;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final statement = await DashboardStatementService.instance.fetchStatement();
    if (!mounted) return;
    setState(() {
      _statement = statement;
      _loading = false;
    });
  }

  Widget _row(_StatementRow row, {required double fontSize, required double vPad}) {
    final isGrand = row.emphasis == _RowEmphasis.grand;
    final isTotal = row.emphasis == _RowEmphasis.total;
    final labelColor = row.labelColor ??
        (isGrand ? amberAccent : (isTotal ? accentPurple : Colors.grey[300]));
    final valueColor = row.negative
        ? roseAccent
        : (row.valueColor ?? (isGrand ? amberAccent : (isTotal ? accentPurple : Colors.white)));
    return Container(
      // Grand Total mirrors the COMPANY section header's look (flat tint, no glow/border).
      decoration: isGrand
          ? BoxDecoration(color: amberAccent.withValues(alpha: 0.14))
          : (isTotal
              ? BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      primaryIndigo.withValues(alpha: 0.28),
                      primaryPurple.withValues(alpha: 0.16),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primaryIndigo.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                )
              : null),
      margin: (isGrand || isTotal) ? const EdgeInsets.symmetric(horizontal: 6, vertical: 3) : null,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: (isGrand || isTotal) ? vPad + 2 : vPad),
      child: Row(
        children: [
          Expanded(
            child: Text(row.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: isGrand || isTotal ? FontWeight.w800 : FontWeight.w600,
                    height: 1.15,
                    color: labelColor)),
          ),
          const SizedBox(width: 8),
          Text(row.value,
              style: TextStyle(
                  fontSize: isGrand ? fontSize + 1 : fontSize,
                  fontWeight: FontWeight.bold,
                  height: 1.15,
                  color: valueColor)),
        ],
      ),
    );
  }

  Widget _buildTabSegments(AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(child: _tabSegment(l10n.mainLabel, _WeeklyTab.main, isFirst: true)),
          Expanded(
              child: _tabSegment(l10n.anticipatedProfitLabel, _WeeklyTab.anticipated,
                  isFirst: false, isLast: true)),
        ],
      ),
    );
  }

  Widget _tabSegment(String label, _WeeklyTab value, {required bool isFirst, bool isLast = false}) {
    final selected = _tab == value;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (_tab != value) setState(() => _tab = value);
        },
        borderRadius: BorderRadius.horizontal(
          left: Radius.circular(isFirst ? 10 : 4),
          right: Radius.circular(isLast ? 10 : 4),
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? primaryIndigo.withValues(alpha: 0.35) : Colors.transparent,
            borderRadius: BorderRadius.horizontal(
              left: Radius.circular(isFirst ? 10 : 4),
              right: Radius.circular(isLast ? 10 : 4),
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: primaryIndigo.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 0),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                letterSpacing: 0.3,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, {required double fontSize, required double vPad, Color? color}) {
    final tint = color ?? accentPurple;
    return Container(
      width: double.infinity,
      color: tint.withValues(alpha: 0.14),
      padding: EdgeInsets.symmetric(vertical: vPad),
      alignment: Alignment.center,
      child: Text(title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              height: 1.1,
              color: tint)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth > 500;
        final compact = !isTablet;
        final statement = _statement ?? const DashboardStatement.empty();
        final sections = _tab == _WeeklyTab.main
            ? _buildSections(statement, l10n)
            : _buildAnticipatedSections(statement, l10n);

        final gap = compact ? 6.0 : 12.0;
        final headerPad = compact ? 5.0 : 8.0;
        final rowFont = compact ? 13.0 : 19.0;
        final headerFont = compact ? 11.0 : 15.0;

        final statementChildren = <Widget>[
          if (_loading)
            const Expanded(
              child: Center(child: CircularProgressIndicator()),
            )
          else
            for (final section in sections) ...[
              if (section.title != null)
                _sectionTitle(section.title!,
                    fontSize: headerFont, vPad: headerPad, color: section.titleColor),
              for (final row in section.rows) ...[
                Expanded(
                  child: Align(
                    alignment: Alignment.center,
                    child: _row(row, fontSize: rowFont, vPad: 0),
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: Colors.white12),
              ],
            ],
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTabSegments(l10n),
            SizedBox(height: gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: statementChildren,
              ),
            ),
          ],
        );
      },
    );
  }
}

