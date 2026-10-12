import 'package:flutter/material.dart';
import '../../models/user_profile.dart';
import '../../theme/app_theme.dart';

// Istogramma delle visioni per mese. Una sola serie: nessuna legenda,
// il titolo sopra la nomina. Barre sottili ancorate alla base, cima arrotondata 4px,
// etichette con i colori del testo (non con l'ambra), numero solo sulla barra più alta;
// il valore di ogni mese è nel tooltip e nell'etichetta per i lettori di schermo.
class MonthlyBars extends StatelessWidget {
  final List<MonthCount> months;
  final double height;

  const MonthlyBars({super.key, required this.months, this.height = 96});

  @override
  Widget build(BuildContext context) {
    final max = months.fold<int>(0, (m, e) => e.count > m ? e.count : m);
    final peakIndex = months.indexWhere((m) => m.count == max && max > 0);

    return Semantics(
      label: "Visioni per mese: ${months.map((m) => "${m.label} ${m.count}").join(", ")}",
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (int i = 0; i < months.length; i++)
              Expanded(
                child: Padding(
                  // 2px di spazio tra le barre
                  padding: EdgeInsets.only(right: i == months.length - 1 ? 0 : 2),
                  child: _Bar(
                    month: months[i],
                    fraction: max == 0 ? 0 : months[i].count / max,
                    showValue: i == peakIndex,
                    isCurrent: i == months.length - 1,
                    height: height,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final MonthCount month;
  final double fraction;
  final bool showValue;
  final bool isCurrent;
  final double height;

  const _Bar({
    required this.month,
    required this.fraction,
    required this.showValue,
    required this.isCurrent,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    // Un mese senza visioni resta visibile come un trattino sulla base
    final barHeight = month.count == 0 ? 2.0 : (height * fraction).clamp(6.0, height);

    return Tooltip(
      message: month.count == 1 ? "${month.label}: 1 visione" : "${month.label}: ${month.count} visioni",
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 18,
            child: showValue
                ? Text(
                    "${month.count}",
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      fontFeatures: AppText.tabular,
                    ),
                  )
                : null,
          ),
          SizedBox(
            height: height,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                child: Container(
                  height: barHeight,
                  decoration: BoxDecoration(
                    color: month.count == 0
                        ? AppColors.line
                        : AppColors.accent.withOpacity(isCurrent ? 1 : 0.75),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            month.label,
            style: TextStyle(
              color: isCurrent ? AppColors.textBody : AppColors.textFaint,
              fontSize: 12,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
