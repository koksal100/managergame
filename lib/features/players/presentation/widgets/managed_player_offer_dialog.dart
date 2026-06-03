import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/game_time.dart';
import '../providers/managed_player_action_provider.dart';
import '../../domain/services/managed_player_action_service.dart';

class ManagedPlayerOfferDialog extends ConsumerStatefulWidget {
  const ManagedPlayerOfferDialog({
    super.key,
    required this.offer,
    required this.gameTime,
  });

  final ManagedPlayerActionOffer offer;
  final GameTime gameTime;

  @override
  ConsumerState<ManagedPlayerOfferDialog> createState() =>
      _ManagedPlayerOfferDialogState();
}

class _ManagedPlayerOfferDialogState
    extends ConsumerState<ManagedPlayerOfferDialog> {
  late int _salary;
  late int _years;
  late int _fee;
  late int _releaseClause;
  late int _loanWeeks;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _salary = widget.offer.suggestedWeeklySalary;
    _years = widget.offer.suggestedYears == 0 ? 3 : widget.offer.suggestedYears;
    _fee = widget.offer.suggestedFee;
    _releaseClause = widget.offer.suggestedReleaseClause == 0
        ? 1000000
        : widget.offer.suggestedReleaseClause;
    _loanWeeks = widget.offer.loanDurationWeeks == 0
        ? 12
        : widget.offer.loanDurationWeeks;
  }

  int get _chance {
    return ref
        .read(managedPlayerActionServiceProvider)
        .calculateNegotiationChance(
          offer: widget.offer,
          salary: _salary,
          years: _years,
          fee: _fee,
          releaseClause: _releaseClause,
          loanWeeks: _loanWeeks,
        );
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor;
    return Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withOpacity(0.35)),
                  ),
                  child: Icon(_headerIcon, color: accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _subtitle,
                        style: const TextStyle(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoRow('Oyuncu', widget.offer.playerName),
                  _infoRow('Mevcut kulüp', widget.offer.currentClubName),
                  if (widget.offer.partnerClubName != null)
                    _infoRow('Karşı taraf', widget.offer.partnerClubName!),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (_showFee)
                      _moneySlider(
                        label: _feeLabel,
                        value: _fee.toDouble(),
                        min: (_fee * 0.7).clamp(10000, 999999999).toDouble(),
                        max: (_fee * 1.5).clamp(50000, 999999999).toDouble(),
                        onChanged: (value) =>
                            setState(() => _fee = value.round()),
                      ),
                    if (_showSalary)
                      _moneySlider(
                        label: _salaryLabel,
                        value: _salary.toDouble(),
                        min: (_salary * 0.75).clamp(1000, 99999999).toDouble(),
                        max: (_salary * 1.6).clamp(5000, 99999999).toDouble(),
                        onChanged: (value) =>
                            setState(() => _salary = value.round()),
                      ),
                    if (_showYears)
                      _stepperRow(
                        label: 'Süre',
                        valueLabel: '$_years yıl',
                        onMinus: () =>
                            setState(() => _years = (_years - 1).clamp(2, 5)),
                        onPlus: () =>
                            setState(() => _years = (_years + 1).clamp(2, 5)),
                      ),
                    if (_showReleaseClause)
                      _moneySlider(
                        label: 'Çıkış maddesi',
                        value: _releaseClause.toDouble(),
                        min: (_releaseClause * 0.6)
                            .clamp(500000, 999999999)
                            .toDouble(),
                        max: (_releaseClause * 1.7)
                            .clamp(1000000, 999999999)
                            .toDouble(),
                        onChanged: (value) =>
                            setState(() => _releaseClause = value.round()),
                      ),
                    if (_showLoanWeeks)
                      _stepperRow(
                        label: 'Kiralık süre',
                        valueLabel: '$_loanWeeks hafta',
                        onMinus: () => setState(
                          () => _loanWeeks = (_loanWeeks - 4).clamp(8, 24),
                        ),
                        onPlus: () => setState(
                          () => _loanWeeks = (_loanWeeks + 4).clamp(8, 24),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Başarı şansı',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '%$_chance',
                  style: TextStyle(
                    color: accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: _chance / 100,
                minHeight: 8,
                backgroundColor: Colors.white10,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Vazgeç'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: Text(_confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    final service = ref.read(managedPlayerActionServiceProvider);

    bool accepted = false;
    switch (widget.offer.type) {
      case ManagedPlayerActionType.renewContract:
        accepted = await service.submitRenewal(
          offer: widget.offer,
          salary: _salary,
          years: _years,
          releaseClause: _releaseClause,
          season: widget.gameTime.season,
          week: widget.gameTime.week,
        );
        break;
      case ManagedPlayerActionType.suggestTransfer:
        accepted = await service.submitTransfer(
          offer: widget.offer,
          fee: _fee,
          salary: _salary,
          years: _years,
          season: widget.gameTime.season,
          week: widget.gameTime.week,
        );
        break;
      case ManagedPlayerActionType.suggestLoan:
        accepted = await service.submitLoan(
          offer: widget.offer,
          fee: _fee,
          salary: _salary,
          durationWeeks: _loanWeeks,
          season: widget.gameTime.season,
          week: widget.gameTime.week,
        );
        break;
    }

    if (!mounted) return;
    Navigator.of(context).pop(accepted);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          accepted ? _successMessage : 'Karşı taraf masadan kalktı.',
        ),
        backgroundColor: accepted ? Colors.teal : Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: Colors.white54)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _moneySlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                _formatMoney(value.round()),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _stepperRow({
    required String label,
    required String valueLabel,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white60,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          _stepperButton(Icons.remove, onMinus),
          Container(
            width: 84,
            alignment: Alignment.center,
            child: Text(
              valueLabel,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          _stepperButton(Icons.add, onPlus),
        ],
      ),
    );
  }

  Widget _stepperButton(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: Colors.white70, size: 16),
      ),
    );
  }

  String _formatMoney(int value) {
    if (value >= 1000000) {
      return '€${(value / 1000000).toStringAsFixed(2)}M';
    }
    if (value >= 1000) {
      return '€${(value / 1000).toStringAsFixed(0)}K';
    }
    return '€$value';
  }

  Color get _accentColor {
    switch (widget.offer.type) {
      case ManagedPlayerActionType.renewContract:
        return Colors.tealAccent;
      case ManagedPlayerActionType.suggestTransfer:
        return Colors.amberAccent;
      case ManagedPlayerActionType.suggestLoan:
        return Colors.lightBlueAccent;
    }
  }

  IconData get _headerIcon {
    switch (widget.offer.type) {
      case ManagedPlayerActionType.renewContract:
        return Icons.assignment_turned_in_rounded;
      case ManagedPlayerActionType.suggestTransfer:
        return Icons.swap_horiz_rounded;
      case ManagedPlayerActionType.suggestLoan:
        return Icons.flight_takeoff_rounded;
    }
  }

  String get _title {
    switch (widget.offer.type) {
      case ManagedPlayerActionType.renewContract:
        return 'Sözleşme yenileme geldi';
      case ManagedPlayerActionType.suggestTransfer:
        return 'Transfer teklifi geldi';
      case ManagedPlayerActionType.suggestLoan:
        return 'Kiralık teklifi geldi';
    }
  }

  String get _subtitle {
    switch (widget.offer.type) {
      case ManagedPlayerActionType.renewContract:
        return 'Kulüp oyuncuyu elde tutmak istiyor.';
      case ManagedPlayerActionType.suggestTransfer:
        return 'İlgilenen kulüple masaya oturuyorsun.';
      case ManagedPlayerActionType.suggestLoan:
        return 'Oyuncu için kiralık vitrin fırsatı doğdu.';
    }
  }

  String get _confirmLabel {
    switch (widget.offer.type) {
      case ManagedPlayerActionType.renewContract:
        return 'Teklifi pazarlıkla';
      case ManagedPlayerActionType.suggestTransfer:
        return 'Transferi pazarlıkla';
      case ManagedPlayerActionType.suggestLoan:
        return 'Kiralamayı pazarlıkla';
    }
  }

  String get _successMessage {
    switch (widget.offer.type) {
      case ManagedPlayerActionType.renewContract:
        return 'Yeni sözleşme imzalandı.';
      case ManagedPlayerActionType.suggestTransfer:
        return 'Transfer anlaşması tamamlandı.';
      case ManagedPlayerActionType.suggestLoan:
        return 'Kiralık anlaşması tamamlandı.';
    }
  }

  String get _feeLabel {
    return widget.offer.type == ManagedPlayerActionType.suggestLoan
        ? 'Kiralık bedeli'
        : 'Bonservis';
  }

  String get _salaryLabel {
    return 'Haftalık ücret';
  }

  bool get _showFee =>
      widget.offer.type == ManagedPlayerActionType.suggestTransfer ||
      widget.offer.type == ManagedPlayerActionType.suggestLoan;

  bool get _showSalary => true;

  bool get _showYears =>
      widget.offer.type != ManagedPlayerActionType.suggestLoan;

  bool get _showReleaseClause =>
      widget.offer.type == ManagedPlayerActionType.renewContract;

  bool get _showLoanWeeks =>
      widget.offer.type == ManagedPlayerActionType.suggestLoan;
}
