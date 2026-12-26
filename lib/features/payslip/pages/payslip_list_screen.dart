import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/shared/ui/app_ui.dart';

class PayslipListScreen extends StatefulWidget {
  const PayslipListScreen({super.key});

  @override
  State<PayslipListScreen> createState() => _PayslipListScreenState();
}

class _PayslipListScreenState extends State<PayslipListScreen> {
  static final _money = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  List<Map<String, dynamic>> _slips = [];
  String _userName = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await UserSession.load();
      if (session == null) throw const ApiException('Please sign in again.');
      final slips = await ApiService.getMyPayslips(session.id);
      if (!mounted) return;
      setState(() {
        _userName = session.name;
        _slips = slips;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static num _amount(Map<String, dynamic> slip, String key) =>
      num.tryParse('${slip[key]}') ?? 0;

  static String _monthLabel(Map<String, dynamic> slip) {
    final month = int.tryParse('${slip['month']}');
    final year = int.tryParse('${slip['year']}');
    if (month == null || year == null || month < 1 || month > 12) {
      return 'Payslip';
    }
    return DateFormat('MMMM yyyy').format(DateTime(year, month));
  }

  void _showDetails(Map<String, dynamic> slip) {
    final employee = slip['employee'];
    final code = employee is Map ? employee['employeeCode']?.toString() : null;
    String money(String key) => _money.format(_amount(slip, key));
    List<Widget> rows(Map<String, String> fields) => [
      for (final MapEntry(:key, value: label) in fields.entries)
        if (_amount(slip, key) != 0) AppField(label, money(key)),
    ];

    final held = _amount(slip, 'heldAmount');
    showAppSheet<void>(
      context,
      (_) => AppSheet(
        title: _monthLabel(slip),
        subtitle: [
          _userName,
          if (code != null && code.isNotEmpty) code,
        ].join(' · '),
        badge: _statusPill(slip),
        children: [
          const Divider(),
          Gap.s,
          const FieldLabel('Earnings'),
          AppField('Basic salary', money('basicSalary')),
          ...rows(const {
            'allowances': 'Allowances',
            'reimbursement': 'Reimbursement',
          }),
          Gap.m,
          const FieldLabel('Deductions'),
          // `deductions` is the total; the rest say what it is made of.
          ...rows(const {
            'leaveDeduction': 'Unpaid leave',
            'halfDeduction': 'Half days',
            'lateDeductionAmount': 'Late arrivals',
            'pfEmployee': 'Provident fund (PF)',
            'esiEmployee': 'ESI',
            'professionalTax': 'Professional tax',
            'tds': 'Income tax (TDS)',
            'loanRecovery': 'Loan recovery',
          }),
          AppField('Total deductions', money('deductions'), bold: true),
          Gap.m,
          BrandCard(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Net salary',
                    style: AppText.body.tint(AppColors.onBrandMuted),
                  ),
                ),
                Text(
                  money('netSalary'),
                  style: AppText.number.tint(AppColors.primaryForeground),
                ),
              ],
            ),
          ),
          if (held > 0) ...[
            Gap.s,
            InlineNote(
              '${_money.format(held)} of this is on hold and will be paid later.',
              color: AppColors.warning,
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusPill(Map<String, dynamic> slip) =>
      '${slip['status']}'.toLowerCase() == 'paid'
      ? const Pill('Paid', AppColors.success)
      : const Pill('Not paid yet', AppColors.warning);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payslips')),
      body: AppListBody(
        onRefresh: _load,
        loading: _loading,
        error: _error,
        empty: _slips.isEmpty
            ? const EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No payslips yet',
                hint: 'They appear here once HR sends them.',
              )
            : null,
        slivers: [
          AppSliverGroup(
            count: _slips.length,
            builder: (_, i) {
              final slip = _slips[i];
              return AppRow(
                leading: const IconTile(
                  Icons.receipt_long_outlined,
                  color: AppColors.success,
                ),
                title: _monthLabel(slip),
                subtitle: _money.format(_amount(slip, 'netSalary')),
                trailing: _statusPill(slip),
                chevron: true,
                onTap: () => _showDetails(slip),
              );
            },
          ),
        ],
      ),
    );
  }
}
