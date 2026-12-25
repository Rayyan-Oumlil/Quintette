import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'backend.dart';
import 'parts.dart';

/// Adds a place, changes it, or records a visit.
class PlaceDialog extends StatefulWidget {
  const PlaceDialog({super.key, required this.backend, required this.cities, this.place});

  final AdminBackend backend;
  final Map<String, String> cities;
  final AdminPlace? place;

  @override
  State<PlaceDialog> createState() => _PlaceDialogState();
}

class _PlaceDialogState extends State<PlaceDialog> with Acting {
  late final _place = widget.place;
  late final _name = TextEditingController(text: _place?.name);
  late final _address = TextEditingController(text: _place?.address);
  late final _areaFr = TextEditingController(text: _place?.areaFr);
  late final _areaEn = TextEditingController(text: _place?.areaEn);
  late final _landmarkFr = TextEditingController(text: _place?.landmarkFr);
  late final _landmarkEn = TextEditingController(text: _place?.landmarkEn);
  late String _city = _place?.cityId ?? widget.cities.keys.first;
  late final _activities = {...?_place?.activities};
  late bool _active = _place?.active ?? true;
  bool _visited = false;

  @override
  void dispose() {
    for (final c in [_name, _address, _areaFr, _areaEn, _landmarkFr, _landmarkEn]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if ([_name, _address, _areaFr, _areaEn].any((c) => c.text.trim().isEmpty) || _activities.isEmpty) {
      return setState(() => errorCode = 'place_incomplete');
    }
    final saved = await act(() => widget.backend.savePlace(
          _place?.id,
          cityId: _city,
          name: _name.text,
          address: _address.text,
          areaFr: _areaFr.text,
          areaEn: _areaEn.text,
          landmarkFr: _landmarkFr.text,
          landmarkEn: _landmarkEn.text,
          activities: _activities,
          active: _active,
          visited: _visited,
        ));
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return AdminDialog(
      title: _place == null ? 'Ajouter un lieu' : 'Modifier le lieu',
      actions: [
        SmallButton('Enregistrer', onPressed: busy ? null : _save),
        SmallButton('Annuler', quiet: true, onPressed: () => Navigator.pop(context)),
      ],
      children: [
        const SupportText('Seulement un lieu public, ouvert à tout le monde.', small: true),
        // A place never moves to another city.
        if (_place == null)
          Semantics(
            label: 'Ville',
            child: DropdownButton<String>(
              value: _city,
              isExpanded: true,
              dropdownColor: context.colors.surface,
              style: AppText.body.copyWith(color: context.colors.text, fontFamily: 'Inter'),
              onChanged: (city) => setState(() => _city = city!),
              items: [
                for (final MapEntry(:key, :value) in widget.cities.entries)
                  DropdownMenuItem(value: key, child: Text(value)),
              ],
            ),
          ),
        LabeledField(label: 'Nom', controller: _name),
        LabeledField(label: 'Adresse', controller: _address),
        LabeledField(
          label: 'Secteur, en français', controller: _areaFr, help: 'Montré dans l’invitation, avant l’adresse exacte.'),
        LabeledField(label: 'Secteur, en anglais', controller: _areaEn),
        LabeledField(label: 'Où se retrouver, en français', controller: _landmarkFr),
        LabeledField(label: 'Où se retrouver, en anglais', controller: _landmarkEn),
        const Text('Activités possibles', style: AppText.bodyStrong),
        ChoiceChips(
          options: activityCodes,
          label: l.choice,
          chosen: _activities,
          onTap: (code) =>
              setState(() => _activities.contains(code) ? _activities.remove(code) : _activities.add(code)),
        ),
        CheckRow(
          label: 'Quelqu’un de l’équipe vient de visiter ce lieu',
          value: _visited,
          onChanged: (v) => setState(() => _visited = v)),
        CheckRow(
          label: 'Utiliser ce lieu pour les groupes', value: _active, onChanged: (v) => setState(() => _active = v)),
        if (error != null) ErrorLine(error!),
      ],
    );
  }
}
