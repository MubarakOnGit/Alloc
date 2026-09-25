import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({Key? key}) : super(key: key);

  static Route<void> route() => MaterialPageRoute(builder: (_) => const AboutScreen());

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String _version = '';
  String _buildNumber = '';

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() {
        _version = info.version;
        _buildNumber = info.buildNumber;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(
        backgroundColor: context.appColors.background,
        elevation: 0,
        title: Text('About', style: AppTypography.title),
        iconTheme: IconThemeData(color: context.appColors.textPrimary),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.p24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 48),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: context.appColors.textPrimary,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.account_balance_wallet, size: 50, color: context.appColors.background),
              ),
              const SizedBox(height: AppSpacing.p24),
              Text('Alloc', style: AppTypography.display),
              const SizedBox(height: AppSpacing.p8),
              Text(
                'Version $_version ($_buildNumber)',
                style: AppTypography.body.copyWith(color: context.appColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.p48),
              Text(
                'Give Every Dirham a Job.',
                style: AppTypography.title,
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              Text(
                '© ${DateTime.now().year} Alloc',
                style: AppTypography.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

