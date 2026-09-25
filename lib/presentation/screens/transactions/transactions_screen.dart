import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_transaction_tile.dart';
import '../../components/app_empty_state.dart';
import '../../components/app_loading_state.dart';
import '../../providers/transaction_providers.dart';
import 'transaction_detail_sheet.dart';

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(filteredTransactionHistoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F11),
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.2, -0.6),
            radius: 1.3,
            colors: isDark
                ? const [Color(0xFF1E40AF), Color(0xFF0F0F11)]
                : [context.appColors.primaryAction.withValues(alpha: 0.1), const Color(0xFF0F0F11)],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAppBar(context),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: _SearchBar(),
              ),
              _buildFilterRow(context, ref, isDark),
              const SizedBox(height: 8),
              Expanded(
                child: historyAsync.when(
                  data: (history) {
                    if (history.isEmpty) {
                      return const AppEmptyState(
                        icon: Icons.receipt_long,
                        title: 'No transactions found',
                        subtitle: 'Try adjusting your filters or search query.',
                      );
                    }
                    return ListView.builder(
                      itemCount: history.length,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      itemBuilder: (context, index) {
                        return AppTransactionTile(
                          entry: history[index],
                          onTap: () => TransactionDetailSheet.show(context, history[index]),
                        );
                      },
                    );
                  },
                  loading: () => const AppLoadingState(),
                  error: (err, _) => Center(
                    child: Text('Error loading transactions: $err', style: AppTypography.caption.copyWith(color: Colors.white)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 16),
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            'Transactions',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(BuildContext context, WidgetRef ref, bool isDark) {
    final currentFilter = ref.watch(transactionFilterProvider);
    
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: TransactionFilter.values.map((filter) {
          final isSelected = currentFilter == filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(
                filter.name[0].toUpperCase() + filter.name.substring(1),
                style: TextStyle(
                  color: isSelected ? Colors.black : Colors.white70,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              selected: isSelected,
              showCheckmark: false,
              onSelected: (_) => ref.read(transactionFilterProvider.notifier).setFilter(filter),
              backgroundColor: isDark ? Colors.white.withValues(alpha: 0.05) : context.appColors.surface.withValues(alpha: 0.1),
              selectedColor: const Color(0xFF34D399),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: isSelected ? Colors.transparent : Colors.white.withValues(alpha: 0.1)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SearchBar extends ConsumerStatefulWidget {
  const _SearchBar({Key? key}) : super(key: key);

  @override
  ConsumerState<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends ConsumerState<_SearchBar> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(transactionSearchQueryProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: _controller,
      onChanged: (value) => ref.read(transactionSearchQueryProvider.notifier).setQuery(value),
      decoration: InputDecoration(
        hintText: 'Search transactions...',
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 15),
        prefixIcon: Icon(Icons.search, color: Colors.white.withValues(alpha: 0.5)),
        suffixIcon: _controller.text.isNotEmpty
            ? IconButton(
                icon: Icon(Icons.clear, color: Colors.white.withValues(alpha: 0.5)),
                onPressed: () {
                  _controller.clear();
                  ref.read(transactionSearchQueryProvider.notifier).setQuery('');
                },
              )
            : null,
        filled: true,
        fillColor: isDark ? const Color(0xFF151E2E) : context.appColors.surfaceElevated.withValues(alpha: 0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF34D399)),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 0),
      ),
      style: const TextStyle(color: Colors.white, fontSize: 15),
    );
  }
}
