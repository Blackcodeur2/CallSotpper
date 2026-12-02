import 'package:material_ui/material_ui.dart';
import '../models/shield_models.dart';

class LogsScreen extends StatelessWidget {
  const LogsScreen({
    super.key,
    required this.state,
    required this.onClearLogs,
  });

  final ShieldState state;
  final Future<void> Function() onClearLogs;

  String _formatDate(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm à $hh:$min';
  }

  @override
  Widget build(BuildContext context) {
    final logs = state.logs;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Appels bloqués',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            if (logs.isNotEmpty)
              TextButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: const Color(0xFF141B29),
                      title: const Text('Vider l\'historique ?'),
                      content: const Text(
                        'Tous les événements enregistrés seront effacés.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Annuler'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Effacer'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    await onClearLogs();
                  }
                },
                icon: const Icon(Icons.delete_sweep_outlined),
                label: const Text('Vider'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (logs.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
            decoration: BoxDecoration(
              color: const Color(0xFF111827),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white10),
            ),
            child: const Column(
              children: [
                Icon(Icons.history_toggle_off, size: 52, color: Colors.white24),
                SizedBox(height: 14),
                Text(
                  'Aucun appel bloqué pour le moment',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                SizedBox(height: 6),
                Text(
                  'Chaque appel téléphonique ou WhatsApp bloqué pendant tes matchs eFootball apparaîtra ici.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ...logs.map((event) {
            final isWhatsapp = event.source == 'WHATSAPP';
            final sourceColor = isWhatsapp
                ? const Color(0xFF25D366)
                : const Color(0xFF38BDF8);
            final actionLabel = switch (event.action) {
              'DECLINED' => 'Refusé auto',
              'MUTED' => 'Masqué',
              _ => 'Rejeté',
            };

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: const Color(0xFF141C2B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: sourceColor.withValues(alpha: 0.18),
                  child: Icon(
                    isWhatsapp ? Icons.chat_bubble_outline : Icons.phone_missed,
                    color: sourceColor,
                  ),
                ),
                title: Text(
                  event.callerName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (event.callerNumber.isNotEmpty &&
                        event.callerNumber != event.callerName)
                      Text(
                        event.callerNumber,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      '${isWhatsapp ? "WhatsApp" : "Téléphone"} • ${_formatDate(event.dateTime)}',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0x22EF4444),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    actionLabel,
                    style: const TextStyle(
                      color: Color(0xFFFCA5A5),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
