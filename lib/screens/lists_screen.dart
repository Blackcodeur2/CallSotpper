import 'package:material_ui/material_ui.dart';
import '../models/shield_models.dart';

class ListsScreen extends StatefulWidget {
  const ListsScreen({
    super.key,
    required this.state,
    required this.onSaveBlacklist,
    required this.onSaveWhitelist,
    required this.onPickContact,
    required this.onTestRule,
  });

  final ShieldState state;
  final Future<void> Function(List<ContactEntry> contacts) onSaveBlacklist;
  final Future<void> Function(List<ContactEntry> contacts) onSaveWhitelist;
  final Future<ContactEntry?> Function() onPickContact;
  final Future<bool> Function(String name, String phone) onTestRule;

  @override
  State<ListsScreen> createState() => _ListsScreenState();
}

class _ListsScreenState extends State<ListsScreen> {
  // 0 = Blacklist, 1 = Whitelist
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.state.mode == ShieldMode.blockList ? 0 : 1;
  }

  List<ContactEntry> get _currentEntries =>
      _selectedTab == 0 ? widget.state.blacklist : widget.state.whitelist;

  Future<void> _saveCurrent(List<ContactEntry> updated) async {
    if (_selectedTab == 0) {
      await widget.onSaveBlacklist(updated);
    } else {
      await widget.onSaveWhitelist(updated);
    }
  }

  Future<void> _addFromContacts() async {
    final picked = await widget.onPickContact();
    if (picked == null) return;
    final updated = List<ContactEntry>.from(_currentEntries)..add(picked);
    await _saveCurrent(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${picked.displayTitle} ajouté à la ${_selectedTab == 0 ? "liste noire" : "liste blanche"}.',
        ),
      ),
    );
  }

  Future<void> _showAddManualDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    final created = await showDialog<ContactEntry>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141B29),
        title: Text(
          _selectedTab == 0
              ? 'Ajouter à la liste noire'
              : 'Ajouter à la liste blanche',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Indique le nom exact du contact (pour WhatsApp) et/ou son numéro (pour les appels classiques).',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Colors.white70,
                  ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nom du contact (tel qu\'affiché sur WhatsApp)',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Numéro de téléphone',
                hintText: 'Ex: +225 07 00 00 00 00 ou 06...',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final phone = phoneCtrl.text.trim();
              if (name.isEmpty && phone.isEmpty) return;
              Navigator.pop(
                ctx,
                ContactEntry(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  name: name,
                  phone: phone,
                ),
              );
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );

    if (created != null) {
      final updated = List<ContactEntry>.from(_currentEntries)..add(created);
      await _saveCurrent(updated);
    }
  }

  Future<void> _showRuleTesterDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    bool? resultBlocked;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF141B29),
          title: const Text('Tester une règle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Mode actuel : ${widget.state.mode == ShieldMode.blockAll ? "Tout bloquer (sauf liste blanche)" : "Liste noire uniquement"}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nom WhatsApp / Contact',
                  prefixIcon: Icon(Icons.person_search),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Numéro appelant',
                  prefixIcon: Icon(Icons.dialpad),
                ),
              ),
              if (resultBlocked != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: resultBlocked!
                        ? const Color(0x33EF4444)
                        : const Color(0x3310B981),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: resultBlocked!
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF10B981),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        resultBlocked! ? Icons.block : Icons.check_circle,
                        color: resultBlocked!
                            ? const Color(0xFFF87171)
                            : const Color(0xFF34D399),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          resultBlocked!
                              ? 'BLOQUÉ automatiquement (appel rejeté / refusé)'
                              : 'AUTORISÉ (l\'appel passera normalement)',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fermer'),
            ),
            FilledButton(
              onPressed: () async {
                final blocked = await widget.onTestRule(
                  nameCtrl.text.trim(),
                  phoneCtrl.text.trim(),
                );
                setDialogState(() {
                  resultBlocked = blocked;
                });
              },
              child: const Text('Tester'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = _currentEntries;
    final isBlacklist = _selectedTab == 0;
    final accent =
        isBlacklist ? const Color(0xFFEF4444) : const Color(0xFF10B981);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Gestion des contacts',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Tester une règle',
                onPressed: _showRuleTesterDialog,
                icon: const Icon(Icons.science_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: [
              ButtonSegment<int>(
                value: 0,
                icon: const Icon(Icons.block),
                label: Text('Liste noire (${widget.state.blacklist.length})'),
              ),
              ButtonSegment<int>(
                value: 1,
                icon: const Icon(Icons.verified_user_outlined),
                label: Text('Liste blanche (${widget.state.whitelist.length})'),
              ),
            ],
            selected: {_selectedTab},
            onSelectionChanged: (selection) {
              setState(() => _selectedTab = selection.first);
            },
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF121A28),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isBlacklist ? Icons.gpp_bad_outlined : Icons.shield_outlined,
                  color: accent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isBlacklist
                        ? 'Utilisée par le mode « Liste noire » : seuls ces contacts seront bloqués (appels classiques + WhatsApp). Ajoute ton ami ici !'
                        : 'Utilisée par le mode « Tout bloquer » : tout le monde est bloqué SAUF ces contacts (famille, urgences).',
                    style: const TextStyle(color: Colors.white70, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _addFromContacts,
                  icon: const Icon(Icons.contacts_outlined),
                  label: const Text('Depuis contacts'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showAddManualDialog,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Saisie manuelle'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (entries.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF111827),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  Icon(
                    isBlacklist ? Icons.person_off_outlined : Icons.group_add,
                    size: 46,
                    color: Colors.white30,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isBlacklist
                        ? 'Aucun contact dans la liste noire'
                        : 'Aucun contact dans la liste blanche',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isBlacklist
                        ? 'Importe le contact de ton ami pour bloquer automatiquement ses appels classiques et WhatsApp.'
                        : 'En mode « Tout bloquer », laisse vide pour tout bloquer, ou ajoute tes proches importants.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                ],
              ),
            )
          else
            ...entries.map((entry) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                color: const Color(0xFF141C2B),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: accent.withValues(alpha: 0.18),
                    child: Icon(
                      isBlacklist ? Icons.block : Icons.check,
                      color: accent,
                    ),
                  ),
                  title: Text(
                    entry.name.isNotEmpty ? entry.name : entry.phone,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: entry.phone.isNotEmpty && entry.name.isNotEmpty
                      ? Text(
                          entry.phone,
                          style: const TextStyle(color: Colors.white60),
                        )
                      : Text(
                          entry.phone.isEmpty
                              ? 'Nom uniquement (WhatsApp)'
                              : 'Numéro uniquement',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.white54,
                    ),
                    onPressed: () async {
                      final updated =
                          entries.where((e) => e.id != entry.id).toList();
                      await _saveCurrent(updated);
                    },
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
