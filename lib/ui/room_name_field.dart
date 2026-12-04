import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';

/// Champ de nom de pièce qui propose les lieux de la liste pendant la frappe. Un nom absent de la
/// liste reste permis : le champ prévient qu'il sera ajouté.
class RoomNameField extends StatefulWidget {
  const RoomNameField({
    super.key,
    required this.controller,
    required this.suggestions,
    required this.label,
    this.autofocus = false,
    this.onChanged,
    this.fieldKey,
  });

  final TextEditingController controller;
  final List<String> suggestions;
  final String label;
  final bool autofocus;
  final VoidCallback? onChanged;

  /// Clé du champ de texte, pour les tests.
  final Key? fieldKey;

  @override
  State<RoomNameField> createState() => _RoomNameFieldState();
}

class _RoomNameFieldState extends State<RoomNameField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  bool _same(String pA, String pB) => pA.trim().toLowerCase() == pB.trim().toLowerCase();

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    // Pas de LayoutBuilder : les boîtes de dialogue demandent des dimensions intrinsèques
    return RawAutocomplete<String>(
        textEditingController: widget.controller,
        focusNode: _focus,
        optionsBuilder: (pValue) {
          final vText = pValue.text.trim().toLowerCase();
          // Un nom déjà complet n'a plus besoin de liste, qui masquerait les champs d'après
          if (widget.suggestions.any((pItem) => _same(pItem, pValue.text))) {
            return const Iterable<String>.empty();
          }

          return widget.suggestions.where((pItem) => pItem.toLowerCase().contains(vText));
        },
        onSelected: (_) => widget.onChanged?.call(),
        fieldViewBuilder: (pContext, pController, pFocus, _) => ListenableBuilder(
          listenable: pController,
          builder: (pContext, _) => TextField(
            key: widget.fieldKey,
            controller: pController,
            focusNode: pFocus,
            autofocus: widget.autofocus,
            decoration: InputDecoration(
              labelText: widget.label,
              helperText:
                  pController.text.trim().isNotEmpty &&
                      !widget.suggestions.any((pItem) => _same(pItem, pController.text))
                  ? vTexts.placeNew
                  : null,
            ),
            onChanged: (_) => widget.onChanged?.call(),
          ),
        ),
        optionsViewBuilder: (pContext, pSelect, pOptions) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200, maxWidth: 300),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final vOption in pOptions)
                    ListTile(
                      key: Key('room-option-$vOption'),
                      dense: true,
                      title: Text(vOption),
                      onTap: () => pSelect(vOption),
                    ),
                ],
              ),
            ),
          ),
        ),
    );
  }
}
