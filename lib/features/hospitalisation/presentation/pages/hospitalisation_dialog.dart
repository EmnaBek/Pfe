import 'package:flutter/material.dart';
import 'package:interface_stage/core/constants/colors_constants.dart';
import 'package:interface_stage/core/session/user_session.dart';
import 'package:interface_stage/features/referentiel/domain/entities/referentiel_entry.dart';

class ReferentielSelectionDialog extends StatefulWidget {
  const ReferentielSelectionDialog({
    required this.type,
    required this.searchController,
    required this.isReferentielLoading,
    required this.referentielError,
    required this.referentielItems,
    required this.onLoadReferentiel,
    required this.onItemTypeLabel,
  });

  final String type;
  final TextEditingController searchController;
  final bool isReferentielLoading;
  final String? referentielError;
  final List<ReferentielEntry> referentielItems;
  final VoidCallback onLoadReferentiel;
  final String Function(String) onItemTypeLabel;

  @override
  State<ReferentielSelectionDialog> createState() =>
      _ReferentielSelectionDialogState();
}

class _ReferentielSelectionDialogState
    extends State<ReferentielSelectionDialog> {
  late List<ReferentielEntry> filteredItems;

  @override
  void initState() {
    super.initState();
    filteredItems = _getFilteredItems(widget.type, '');
  }

  List<ReferentielEntry> _getFilteredItems(String type, String query) {
    final String? structureType = UserSession.structureType.value;
    return widget.referentielItems
        .where((item) {
          final String category = item.category.toLowerCase();
          if (type == 'affection') {
            return category.contains('cim');
          }
          if (type == 'acte') {
            return category.contains('acte');
          }
          if (type == 'medicament') {
            return category.contains('pharm') || category.contains('med');
          }
          if (type == 'labo') {
            return category.contains('labo');
          }
          if (type == 'radio') {
            return category.contains('radio');
          }
          return true;
        })
        .where((item) => item.matchesStructure(structureType))
        .where((item) {
          if (query.isEmpty) return true;
          final lowerQuery = query.toLowerCase();
          return item.displayLabel.toLowerCase().contains(lowerQuery) ||
              item.code.toLowerCase().contains(lowerQuery);
        })
        .toList();
  }

  void _onSearchChanged(String value) {
    setState(() {
      filteredItems = _getFilteredItems(widget.type, value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Choisir ${widget.onItemTypeLabel(widget.type)}'),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: widget.isReferentielLoading
            ? const Center(child: CircularProgressIndicator())
            : widget.referentielError != null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.referentielError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () {
                          // Return a special token to the caller so it can reload
                          // the referentiel after the dialog is dismissed.
                          Navigator.pop(context, '__reload__');
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Recharger'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kGreen,
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      TextField(
                        controller: widget.searchController,
                        autofocus: true,
                        onChanged: _onSearchChanged,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Rechercher dans le référentiel...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: filteredItems.isEmpty
                            ? Center(
                                child: Text(
                                  'Aucun élément trouvé pour ${widget.onItemTypeLabel(widget.type)}.',
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : ListView.builder(
                                itemCount: filteredItems.length,
                                itemBuilder: (context, index) {
                                  final item = filteredItems[index];
                                  return ListTile(
                                    key:
                                        ValueKey('${widget.type}-${item.code}'),
                                    dense: true,
                                    title: Text(item.displayLabel),
                                    subtitle: item.code.isEmpty
                                        ? null
                                        : Text(item.code),
                                    trailing: const Icon(
                                      Icons.add_circle_outline,
                                      color: kGreen,
                                    ),
                                    onTap: () {
                                      Navigator.pop(context, item.displayValue);
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    super.dispose();
  }
}
