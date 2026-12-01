import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/weekly_decision_provider.dart';

class WeeklyDecisionDialog extends ConsumerStatefulWidget {
  const WeeklyDecisionDialog({super.key, required this.decision});

  final WeeklyDecision decision;

  @override
  ConsumerState<WeeklyDecisionDialog> createState() =>
      _WeeklyDecisionDialogState();
}

class _WeeklyDecisionDialogState extends ConsumerState<WeeklyDecisionDialog> {
  bool _submitting = false;

  Color get _accentColor {
    switch (widget.decision.category) {
      case WeeklyDecisionCategory.finance:
        return const Color(0xFFFFD166);
      case WeeklyDecisionCategory.playerDevelopment:
        return const Color(0xFF64FFDA);
      case WeeklyDecisionCategory.playerRelationship:
        return const Color(0xFF7C9BFF);
      case WeeklyDecisionCategory.clubRelationship:
        return const Color(0xFFFF8A65);
      case WeeklyDecisionCategory.reputation:
        return const Color(0xFFBA68C8);
      case WeeklyDecisionCategory.riskManagement:
        return const Color(0xFFFF6B6B);
    }
  }

  IconData get _categoryIcon {
    switch (widget.decision.category) {
      case WeeklyDecisionCategory.finance:
        return Icons.attach_money_rounded;
      case WeeklyDecisionCategory.playerDevelopment:
        return Icons.trending_up_rounded;
      case WeeklyDecisionCategory.playerRelationship:
        return Icons.handshake_rounded;
      case WeeklyDecisionCategory.clubRelationship:
        return Icons.shield_outlined;
      case WeeklyDecisionCategory.reputation:
        return Icons.workspace_premium_rounded;
      case WeeklyDecisionCategory.riskManagement:
        return Icons.warning_amber_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(
              color: const Color(0xFF181818).withOpacity(0.92),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: 30,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DecisionHeader(
                  title: widget.decision.title,
                  categoryLabel: widget.decision.categoryLabel,
                  icon: _categoryIcon,
                  accentColor: _accentColor,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.decision.description,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'SEÇENEKLER',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final option in widget.decision.options) ...[
                        _DecisionOptionCard(
                          option: option,
                          accentColor: _accentColor,
                          disabled: _submitting,
                          onTap: () => _applyOption(option),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _applyOption(WeeklyDecisionOption option) async {
    setState(() => _submitting = true);
    await ref.read(weeklyDecisionServiceProvider).applyDecisionOption(option);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }
}

class _DecisionHeader extends StatelessWidget {
  const _DecisionHeader({
    required this.title,
    required this.categoryLabel,
    required this.icon,
    required this.accentColor,
  });

  final String title;
  final String categoryLabel;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accentColor.withOpacity(0.22), const Color(0xFF101010)],
        ),
        border: Border(
          bottom: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accentColor.withOpacity(0.35)),
            ),
            child: Icon(icon, color: accentColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Text(
                    categoryLabel,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DecisionOptionCard extends StatelessWidget {
  const _DecisionOptionCard({
    required this.option,
    required this.accentColor,
    required this.onTap,
    required this.disabled,
  });

  final WeeklyDecisionOption option;
  final Color accentColor;
  final VoidCallback onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(disabled ? 0.04 : 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: disabled ? Colors.white10 : accentColor.withOpacity(0.18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    option.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: disabled ? Colors.white24 : accentColor,
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                option.summary,
                style: TextStyle(
                  color: disabled ? Colors.white38 : Colors.white70,
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
