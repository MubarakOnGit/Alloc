import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/onboarding_controller.dart';
import '../../providers/onboarding_providers.dart';
import '../main_shell.dart';

class OnboardingIntroScreen extends ConsumerStatefulWidget {
  const OnboardingIntroScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const OnboardingIntroScreen());

  @override
  ConsumerState<OnboardingIntroScreen> createState() => _OnboardingIntroScreenState();
}

class _OnboardingIntroScreenState extends ConsumerState<OnboardingIntroScreen> {
  int currentStep = 0;
  String selectedCurrency = 'INR';

  final List<Map<String, dynamic>> currencies = const [
    {'code': 'INR', 'symbol': '₹', 'name': 'Indian Rupee'},
    {'code': 'AED', 'symbol': 'AED', 'name': 'UAE Dirham'},
    {'code': 'USD', 'symbol': '\$', 'name': 'US Dollar'},
    {'code': 'EUR', 'symbol': '€', 'name': 'Euro'},
    {'code': 'GBP', 'symbol': '£', 'name': 'British Pound'},
    {'code': 'SAR', 'symbol': 'SAR', 'name': 'Saudi Riyal'},
  ];

  static const Color dark = Color(0xFF171A15);
  static const Color lime = Color(0xFFB9F36B);
  static const Color muted = Color(0xFF858A80);
  static const Color border = Color(0xFFE8EAE3);
  static const Color canvas = Color(0xFFF6F7F3);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(onboardingControllerProvider.notifier).loadCategories();
    });
  }

  Future<void> nextStep() async {
    final ctrl = ref.read(onboardingControllerProvider.notifier);

    if (currentStep == 0) {
      setState(() => currentStep = 1);
    } else if (currentStep == 1) {
      await ctrl.selectCurrency(selectedCurrency);
      final state = ref.read(onboardingControllerProvider);
      if (state.categories.isEmpty) {
        await ctrl.bootstrapDefaultCategories();
      }
      setState(() => currentStep = 2);
    } else if (currentStep == 2) {
      await ctrl.saveAllocationConfig();
      setState(() => currentStep = 3);
    } else {
      // Step 3 -> Complete onboarding
      final done = await ctrl.completeOnboarding();
      if (done && mounted) {
        ref.invalidate(isOnboardingCompleteProvider);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainShell()),
          (route) => false,
        );
      }
    }
  }

  void previousStep() {
    if (currentStep > 0) {
      setState(() => currentStep--);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onboardingState = ref.watch(onboardingControllerProvider);

    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: _buildCurrentStep(onboardingState),
              ),
            ),
            _bottomControls(onboardingState.isLoading),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      child: Row(
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: dark,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.grid_view_rounded, color: lime, size: 19),
              ),
              const SizedBox(width: 9),
              const Text(
                'alloc',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                  color: dark,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            '${currentStep + 1} OF 4',
            style: const TextStyle(
              color: muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStep(OnboardingState state) {
    switch (currentStep) {
      case 0:
        return _welcomeStep();
      case 1:
        return _currencyStep();
      case 2:
        return _bucketsStep(state);
      default:
        return _readyStep(state);
    }
  }

  // STEP 1 — WELCOME
  Widget _welcomeStep() {
    return SingleChildScrollView(
      key: const ValueKey('welcome'),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          _welcomeIllustration(),
          const SizedBox(height: 35),
          _eyebrow('A BETTER WAY TO MANAGE MONEY'),
          const SizedBox(height: 13),
          const Text(
            'Give every\nrupee a purpose.',
            style: TextStyle(
              color: dark,
              fontSize: 39,
              height: 1.08,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Alloc helps you divide your income into meaningful '
            'buckets, so you always know where your money belongs.',
            style: TextStyle(
              fontSize: 15,
              height: 1.65,
              color: muted,
            ),
          ),
          const SizedBox(height: 27),
          _featureRow(
            Icons.pie_chart_outline_rounded,
            'Plan before you spend',
            'Give every part of your income a purpose.',
          ),
          const SizedBox(height: 19),
          _featureRow(
            Icons.account_balance_wallet_outlined,
            'Stay in control',
            'See what is available in every bucket.',
          ),
          const SizedBox(height: 19),
          _featureRow(
            Icons.swap_horiz_rounded,
            'Stay flexible',
            'Move money between buckets when needed.',
          ),
        ],
      ),
    );
  }

  Widget _welcomeIllustration() {
    return Container(
      width: double.infinity,
      height: 245,
      decoration: BoxDecoration(
        color: dark,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -22,
            top: -22,
            child: Container(
              width: 135,
              height: 135,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.035),
              ),
            ),
          ),
          Positioned(
            left: 24,
            top: 25,
            child: Text(
              'YOUR MONEY, ORGANIZED',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 10,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Positioned(
            left: 24,
            top: 58,
            child: Text(
              '₹50,000',
              style: TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.5,
              ),
            ),
          ),
          Positioned(
            left: 24,
            top: 105,
            child: Text(
              'Your income. Your plan.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 12,
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 27,
            child: Row(
              children: [
                _miniAllocation('Needs', '40%', const Color(0xFFB9F36B)),
                const SizedBox(width: 8),
                _miniAllocation('Savings', '40%', const Color(0xFF9CC9F5)),
                const SizedBox(width: 8),
                _miniAllocation('Other', '20%', const Color(0xFFE9B88A)),
              ],
            ),
          ),
          Positioned(
            right: 24,
            top: 48,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: lime,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: lime.withValues(alpha: 0.2),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: const Icon(Icons.check_rounded, color: dark, size: 30),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniAllocation(String title, String percent, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              percent,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // STEP 2 — CURRENCY
  Widget _currencyStep() {
    return SingleChildScrollView(
      key: const ValueKey('currency'),
      padding: const EdgeInsets.fromLTRB(24, 27, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepIcon(Icons.currency_exchange_rounded),
          const SizedBox(height: 28),
          _eyebrow('STEP 01 · YOUR PREFERENCES'),
          const SizedBox(height: 12),
          Text('Choose your\ncurrency.', style: _headingStyle()),
          const SizedBox(height: 13),
          Text(
            'This is the currency Alloc will use to display '
            'your balances and transactions.',
            style: _descriptionStyle(),
          ),
          const SizedBox(height: 30),
          const Text(
            'PRIMARY CURRENCY',
            style: TextStyle(
              color: muted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 13),
          ...currencies.map((currency) {
            final selected = selectedCurrency == currency['code'];
            return GestureDetector(
              onTap: () => setState(() => selectedCurrency = currency['code']),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFFF0F7E7) : Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color: selected ? lime : border,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 43,
                      height: 43,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? lime : const Color(0xFFF3F4EF),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Text(
                        currency['symbol'],
                        style: const TextStyle(
                          color: dark,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currency['name'],
                            style: const TextStyle(
                              color: dark,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            currency['code'],
                            style: const TextStyle(color: muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_circle_rounded, color: dark, size: 22)
                    else
                      const Icon(Icons.circle_outlined, color: border, size: 22),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          _infoBanner('You can change your preferred currency later in settings.'),
        ],
      ),
    );
  }

  // STEP 3 — BUCKETS
  Widget _bucketsStep(OnboardingState state) {
    final buckets = [
      {
        'name': 'Necessary',
        'percent': '40%',
        'description': 'Rent, food, bills and essentials',
        'icon': Icons.home_rounded,
        'color': const Color(0xFFB9F36B),
      },
      {
        'name': 'Savings',
        'percent': '40%',
        'description': 'Future plans and financial growth',
        'icon': Icons.account_balance_wallet_rounded,
        'color': const Color(0xFF9CC9F5),
      },
      {
        'name': 'Backup',
        'percent': '10%',
        'description': 'Unexpected expenses',
        'icon': Icons.shield_rounded,
        'color': const Color(0xFFE9B88A),
      },
      {
        'name': 'Giving',
        'percent': '5%',
        'description': 'Charity and helping others',
        'icon': Icons.favorite_rounded,
        'color': const Color(0xFFE7A7B5),
      },
      {
        'name': 'Lifestyle',
        'percent': '5%',
        'description': 'Enjoyment and personal spending',
        'icon': Icons.spa_rounded,
        'color': const Color(0xFFC5B4EF),
      },
    ];

    return SingleChildScrollView(
      key: const ValueKey('buckets'),
      padding: const EdgeInsets.fromLTRB(24, 27, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepIcon(Icons.donut_large_rounded),
          const SizedBox(height: 28),
          _eyebrow('STEP 02 · YOUR MONEY STRUCTURE'),
          const SizedBox(height: 12),
          Text('Give your money\nits place.', style: _headingStyle()),
          const SizedBox(height: 13),
          Text(
            'Every time you receive income, Alloc divides it '
            'across your buckets based on your chosen percentages.',
            style: _descriptionStyle(),
          ),
          const SizedBox(height: 25),
          Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              color: dark,
              borderRadius: BorderRadius.circular(21),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'YOUR ALLOCATION',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: lime,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '100% TOTAL',
                        style: TextStyle(
                          color: dark,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    children: [
                      _allocationSegment(40, const Color(0xFFB9F36B)),
                      _allocationSegment(40, const Color(0xFF9CC9F5)),
                      _allocationSegment(10, const Color(0xFFE9B88A)),
                      _allocationSegment(5, const Color(0xFFE7A7B5)),
                      _allocationSegment(5, const Color(0xFFC5B4EF)),
                    ],
                  ),
                ),
                const SizedBox(height: 13),
                Text(
                  'Your entire income has a purpose.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 23),
          ...buckets.map((bucket) => Container(
                margin: const EdgeInsets.only(bottom: 11),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: bucket['color'] as Color,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        bucket['icon'] as IconData,
                        color: dark,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bucket['name'] as String,
                            style: const TextStyle(
                              color: dark,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            bucket['description'] as String,
                            style: const TextStyle(
                              color: muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      bucket['percent'] as String,
                      style: const TextStyle(
                        color: dark,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              )),
          const SizedBox(height: 8),
          _infoBanner(
            'These are starter buckets. You can customize their names '
            'and percentages later in your Buckets tab.',
          ),
        ],
      ),
    );
  }

  Widget _allocationSegment(double flex, Color color) {
    return Expanded(
      flex: flex.toInt(),
      child: Container(height: 12, color: color),
    );
  }

  // STEP 4 — READY
  Widget _readyStep(OnboardingState state) {
    return SingleChildScrollView(
      key: const ValueKey('ready'),
      padding: const EdgeInsets.fromLTRB(24, 27, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 35),
          Container(
            width: 116,
            height: 116,
            decoration: BoxDecoration(
              color: lime,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: lime.withValues(alpha: 0.3),
                  blurRadius: 35,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: const Icon(Icons.check_rounded, color: dark, size: 57),
          ),
          const SizedBox(height: 35),
          _eyebrow('YOUR SETUP IS READY'),
          const SizedBox(height: 13),
          Text(
            'You’re ready\nto take control.',
            textAlign: TextAlign.center,
            style: _headingStyle().copyWith(fontSize: 38),
          ),
          const SizedBox(height: 15),
          Text(
            'Your Alloc journey starts here. A clearer picture '
            'of your money, one decision at a time.',
            textAlign: TextAlign.center,
            style: _descriptionStyle(),
          ),
          const SizedBox(height: 36),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(21),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
            ),
            child: const Column(
              children: [
                _SummaryRow('Primary currency', 'Indian Rupee (INR)'),
                SizedBox(height: 17),
                Divider(color: border, height: 1),
                SizedBox(height: 17),
                _SummaryRow('Your buckets', '5 categories'),
                SizedBox(height: 17),
                Divider(color: border, height: 1),
                SizedBox(height: 17),
                _SummaryRow('Income allocation', '100% total'),
                SizedBox(height: 17),
                Divider(color: border, height: 1),
                SizedBox(height: 17),
                _SummaryRow('Budget structure', 'Ready'),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline_rounded, color: muted, size: 15),
              SizedBox(width: 7),
              Text(
                'Your money. Your decisions. Your control.',
                style: TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // SHARED COMPONENTS
  Widget _stepIcon(IconData icon) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: lime,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Icon(icon, color: dark, size: 26),
    );
  }

  Widget _eyebrow(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xFF777D70),
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.5,
      ),
    );
  }

  TextStyle _headingStyle() {
    return const TextStyle(
      color: dark,
      fontSize: 38,
      height: 1.1,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.7,
    );
  }

  TextStyle _descriptionStyle() {
    return const TextStyle(
      color: muted,
      fontSize: 14,
      height: 1.65,
    );
  }

  Widget _featureRow(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: dark, size: 20),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: dark,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(color: muted, fontSize: 11, height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoBanner(String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2EA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: muted, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: muted,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomControls(bool isLoading) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 15, 24, 20),
      decoration: const BoxDecoration(
        color: canvas,
        border: Border(top: BorderSide(color: border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: List.generate(4, (index) {
              final active = index <= currentStep;
              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: EdgeInsets.only(right: index == 3 ? 0 : 7),
                  height: 4,
                  decoration: BoxDecoration(
                    color: active ? dark : const Color(0xFFE0E3DA),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              if (currentStep > 0)
                SizedBox(
                  height: 54,
                  width: 54,
                  child: OutlinedButton(
                    onPressed: previousStep,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: dark,
                      side: const BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    child: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
              if (currentStep > 0) const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : nextStep,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                currentStep == 3
                                    ? 'Get started'
                                    : currentStep == 0
                                        ? 'Let’s get started'
                                        : 'Continue',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Icon(Icons.arrow_forward_rounded, size: 18),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
          if (currentStep == 0) ...[
            const SizedBox(height: 12),
            const Text(
              'A simpler relationship with money.',
              style: TextStyle(color: muted, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(color: _OnboardingIntroScreenState.muted, fontSize: 13),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: _OnboardingIntroScreenState.dark,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
