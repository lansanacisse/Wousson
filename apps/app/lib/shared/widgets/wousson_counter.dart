import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';

/// Compteur a gros boutons, pour la saisie de terrain.
///
/// `docs/roles-access.md` demande pour les ecrans de saisie : « gros boutons,
/// aucun clavier obligatoire quand c'est evitable ». La raison est
/// concrete, on saisit debout dans un poulailler, parfois sous la pluie,
/// avec des mains sales.
///
/// Les cibles font 56 px, bien au-dela des 44 px minimum du design system.
///
/// DEUX FACONS DE SAISIR, et il en faut deux. Les boutons `+` et `−`
/// conviennent a un ajustement, une poule morte de plus, deux alveoles
/// de moins. Ils ne conviennent PAS a une valeur precise : atteindre 340 kg
/// par pas de dix demanderait trente-quatre appuis.
///
/// La valeur est donc un champ : on la touche, on tape le chiffre exact.
/// Obliger a choisir entre les deux ferait perdre l'un des deux usages, et
/// les deux existent sur le terrain.
///
/// Deux tailles seulement : [WoussonCounterSize.large] pour la valeur
/// principale d'un ecran, [WoussonCounterSize.compact] pour les valeurs
/// secondaires qu'on ajuste rarement.
enum WoussonCounterSize {
  large(56, 48),
  compact(44, 28);

  const WoussonCounterSize(this.button, this.valueSize);

  final double button;
  final double valueSize;
}

class WoussonCounter extends StatefulWidget {
  const WoussonCounter({
    required this.value,
    required this.onChanged,
    this.minimum = 0,
    this.maximum = 9999,
    this.step = 1,
    this.size = WoussonCounterSize.large,
    this.enabled = true,
    this.label,
    this.aboveMaximumText,
    super.key,
  });

  /// La valeur saisie, telle quelle : elle peut sortir des bornes.
  final int value;

  /// Recoit toute frappe lisible, hors bornes comprise. A l'ecran appelant
  /// de refuser l'enregistrement tant que [accepts] est faux.
  final ValueChanged<int> onChanged;

  /// Plancher. Vaut 1 la ou zero n'aurait pas de sens : declarer zero
  /// mortalite n'est pas une declaration.
  final int minimum;
  final int maximum;

  /// Pas d'incrementation. Les alveoles se comptent une par une, mais un
  /// ecran qui compterait en dizaines peut le demander.
  final int step;

  final WoussonCounterSize size;
  final bool enabled;
  final String? label;

  /// Ce que dit le champ au-dessus du maximum, quand l'ecran sait le dire
  /// mieux que « le maximum possible ici » : l'effectif a cette date.
  final String? aboveMaximumText;

  /// La valeur est-elle dans les bornes ? Meme regle que le message.
  static bool accepts(int value, {int minimum = 0, int maximum = 9999}) =>
      value >= minimum && value <= maximum;

  @override
  State<WoussonCounter> createState() => _WoussonCounterState();
}

class _WoussonCounterState extends State<WoussonCounter> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.value}',
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Un champ vide n'a rien remonte : a la sortie, il reprend la valeur
    // courante plutot que de rester blanc.
    _focus.addListener(() {
      if (!_focus.hasFocus) _syncFromWidget();
    });
  }

  @override
  void didUpdateWidget(WoussonCounter old) {
    super.didUpdateWidget(old);
    // Les boutons `+` et `−` changent la valeur depuis l'exterieur : le
    // champ doit suivre. On ne touche pas au texte pendant la frappe, sans
    // quoi le curseur sauterait a chaque caractere.
    if (widget.value != old.value && !_focus.hasFocus) _syncFromWidget();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _syncFromWidget() {
    final text = '${widget.value}';
    if (_controller.text != text) _controller.text = text;
  }

  /// Remonte la saisie clavier telle quelle, meme hors bornes.
  ///
  /// UNE SAISIE NE SE CORRIGE JAMAIS EN SILENCE. Ramener 1000 a 495 faisait
  /// enregistrer un nombre que personne n'avait tape ; la valeur reste, le
  /// champ dit pourquoi elle est refusee, et l'ecran n'enregistre pas.
  ///
  /// UN CHAMP VIDE N'EST PAS ZERO pendant la frappe : effacer pour retaper
  /// est un geste normal. On ne remonte rien tant que le champ est vide.
  void _onTyped(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    final parsed = int.tryParse(trimmed);
    if (parsed == null) return;

    if (parsed != widget.value) widget.onChanged(parsed);
  }

  /// Un appui sur `+` ou `−` reecrit le champ meme s'il a le focus : sinon
  /// « 1000 » resterait affiche pendant que la borne part au serveur.
  void _step(int value) {
    final text = '$value';
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = widget;
    final l = context.l10n;

    final String? refusal;
    if (w.value > w.maximum) {
      refusal =
          w.aboveMaximumText ?? l.commonCounterAboveMaximum(w.value, w.maximum);
    } else if (w.value < w.minimum) {
      refusal = l.commonCounterBelowMinimum(w.value, w.minimum);
    } else {
      refusal = null;
    }

    // Les boutons restent bornes. Hors bornes, ils ramenent a la borne la
    // plus proche : c'est un geste, pas une correction silencieuse.
    final down = w.value > w.maximum ? w.maximum : w.value - w.step;
    final up = w.value < w.minimum ? w.minimum : w.value + w.step;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (w.label != null) ...<Widget>[
          Text(
            w.label!,
            style: theme.textTheme.labelSmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],
        Row(
          children: <Widget>[
            _CounterButton(
              icon: Icons.remove,
              dimension: w.size.button,
              semanticLabel:
                  '${l.commonDecrease}${w.label == null ? '' : ' ${w.label}'}',
              onPressed: w.enabled && down >= w.minimum && down <= w.maximum
                  ? () => _step(down)
                  : null,
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                enabled: w.enabled,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                // Le clavier se ferme sur « Terminer » plutot que de
                // masquer le bouton d'enregistrement, qui est juste en
                // dessous sur tous les ecrans de saisie.
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _focus.unfocus(),
                onChanged: _onTyped,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontSize: w.size.valueSize,
                ),
                decoration: const InputDecoration(
                  // Sans cadre : le champ se lit comme un nombre, pas comme
                  // un formulaire. Les deux boutons de part et d'autre
                  // suffisent a dire qu'il est reglable.
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            _CounterButton(
              icon: Icons.add,
              dimension: w.size.button,
              semanticLabel:
                  '${l.commonIncrease}${w.label == null ? '' : ' ${w.label}'}',
              onPressed: w.enabled && up >= w.minimum && up <= w.maximum
                  ? () => _step(up)
                  : null,
            ),
          ],
        ),
        if (refusal != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            refusal,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.redAccent,
            ),
          ),
        ],
      ],
    );
  }
}

class _CounterButton extends StatelessWidget {
  const _CounterButton({
    required this.icon,
    required this.dimension,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final double dimension;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: dimension,
      child: Material(
        color: onPressed == null
            ? WoussonColors.border
            : WoussonColors.bluePrimary,
        borderRadius: WoussonRadius.controlBorder,
        child: InkWell(
          onTap: onPressed,
          borderRadius: WoussonRadius.controlBorder,
          child: Icon(
            icon,
            semanticLabel: semanticLabel,
            color: onPressed == null
                ? WoussonColors.textMuted
                : WoussonColors.white,
          ),
        ),
      ),
    );
  }
}
