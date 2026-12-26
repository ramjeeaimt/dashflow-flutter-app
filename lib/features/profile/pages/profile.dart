import 'package:dashflow/company/pages/notifications_page.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/core/app_version.dart';
import 'package:dashflow/core/archive/screens/archive_screen.dart';
import 'package:dashflow/features/payslip/pages/payslip_list_screen.dart';
import 'package:dashflow/features/profile/pages/change_password_dialog.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  UserSession? _session;
  String _department = '';
  String _designation = '';
  String _employeeCode = '';
  String _phone = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _named(dynamic value) =>
      (value is Map ? value['name'] : value)?.toString().trim() ?? '';

  Future<void> _load() async {
    final session = await UserSession.load();
    if (session == null || !mounted) return;
    setState(() {
      _session = session;
      _phone = session.user['phone']?.toString().trim() ?? '';
    });
    // Department, designation, phone, and code are not part of the login answer.
    try {
      final employee = await ApiService.getMyEmployee(session.id);
      if (employee == null || !mounted) return;
      final empUser = employee['user'] is Map ? employee['user'] as Map : null;
      final phone =
          (employee['phone'] ?? empUser?['phone'])?.toString().trim() ?? '';
      setState(() {
        _department = _named(employee['department']);
        _designation = _named(employee['designation']);
        _employeeCode = employee['employeeCode']?.toString().trim() ?? '';
        if (phone.isNotEmpty) _phone = phone;
      });
    } catch (e) {
      debugPrint('Employee details unavailable: $e');
    }
  }

  Future<void> _changePassword() async {
    final changed = await showAppSheet<bool>(
      context,
      (_) => ChangePasswordSheet(email: _session?.email ?? ''),
    );
    if (changed == true && mounted) showMessage(context, 'Password changed.');
  }

  Future<void> _logout() async {
    final sure = await confirmAction(
      context,
      title: 'Log out?',
      message: 'You will need your email and password to sign in again.',
      action: 'Log out',
      danger: true,
    );
    if (sure) await ApiService.signOut();
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final role = session?.roleLabel ?? '';
    final roleOrTitle = _designation.isNotEmpty ? _designation : role;
    final subtitle = [
      if (roleOrTitle.isNotEmpty) roleOrTitle,
      if (_department.isNotEmpty) _department,
    ].join(' · ');
    final email = session?.email ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: AppSpace.tabPage(context),
        children: [
          BrandCard(
            shadow: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpace.xxs),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.onBrandFaint,
                          width: 1.5,
                        ),
                      ),
                      child: Avatar(
                        session?.name ?? '',
                        size: 58,
                        onBrand: true,
                      ),
                    ),
                    Gap.l,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  session?.name ?? 'Loading...',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.title.tint(
                                    AppColors.primaryForeground,
                                  ),
                                ),
                              ),
                              if (_employeeCode.isNotEmpty) ...[
                                Gap.s,
                                Pill.onBrand(_employeeCode),
                              ],
                            ],
                          ),
                          if (subtitle.isNotEmpty) ...[
                            Gap.xs,
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.secondary.tint(
                                AppColors.onBrandMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (email.isNotEmpty || _phone.isNotEmpty) ...[
                  Gap.m,
                  Container(height: 1, color: AppColors.onBrandFaint),
                  Gap.m,
                  if (email.isNotEmpty) _metaRow(Iconsax.sms, email),
                  if (email.isNotEmpty && _phone.isNotEmpty) Gap.xs,
                  if (_phone.isNotEmpty) _metaRow(Iconsax.call, _phone),
                ],
              ],
            ),
          ),
          Gap.l,
          AppGroup(
            children: [
              _item(
                Iconsax.receipt_2,
                AppColors.success,
                'Payslips',
                () => _open(const PayslipListScreen()),
              ),
              _item(
                Iconsax.archive,
                AppColors.accent,
                'Documents',
                () => _open(const ArchiveScreen()),
              ),
              _item(
                Iconsax.notification,
                AppColors.warning,
                'Notifications',
                () => _open(const NotificationsPage()),
              ),
              _item(
                Iconsax.lock,
                AppColors.primary,
                'Change password',
                _changePassword,
              ),
            ],
          ),
          Gap.l,
          AppGroup(
            children: [
              AppRow(
                leading: const IconTile(Iconsax.logout, color: AppColors.error),
                title: 'Log out',
                titleStyle: AppText.strong.tint(AppColors.error),
                onTap: _logout,
              ),
            ],
          ),
          Gap.l,
          const Text(
            'Dashflow $appVersion',
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
        ],
      ),
    );
  }

  Widget _metaRow(IconData icon, String text) => Row(
    children: [
      Icon(icon, size: 15, color: AppColors.onBrandMuted),
      Gap.s,
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.secondary.tint(AppColors.onBrandMuted),
        ),
      ),
    ],
  );

  Widget _item(IconData icon, Color color, String title, VoidCallback onTap) =>
      AppRow(
        leading: IconTile(icon, color: color),
        title: title,
        chevron: true,
        onTap: onTap,
      );
}
