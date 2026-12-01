import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Le serveur rédige un refus de plafond comme un titre suivi d'une ligne
/// « libellé : montant » par information.
bool isLimitError(String message) =>
    message.startsWith('Plafond ') && message.contains('dépassé');

/// Refus affiché sous un formulaire, dans un encadré rouge.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message,
                style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4)),
          ),
        ],
      ),
    );
  }
}

/// Boîte de dialogue d'un plafond dépassé : le motif, puis le détail des
/// montants en deux colonnes.
Future<void> showLimitDialog(BuildContext context, String message) {
  final lines = message.split('\n');

  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded,
          color: AppColors.danger, size: 44),
      title: const Text('Plafond dépassé', textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(lines.first,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            for (final line in lines.skip(1)) _AmountRow(line),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Compris'),
        ),
      ],
    ),
  );
}

class _AmountRow extends StatelessWidget {
  const _AmountRow(this.line);

  final String line;

  @override
  Widget build(BuildContext context) {
    final separator = line.indexOf(' : ');
    if (separator == -1) return Text(line);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(line.substring(0, separator))),
          const SizedBox(width: 12),
          Text(line.substring(separator + 3),
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
