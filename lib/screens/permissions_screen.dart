import 'package:material_ui/material_ui.dart';
import '../models/shield_models.dart';

class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({
    super.key,
    required this.state,
    required this.onRequestCallScreening,
    required this.onOpenNotificationListener,
    required this.onOpenDndSettings,
    required this.onRequestBatteryExemption,
    required this.onRequestPostNotifications,
    required this.onOpenMobileNetworkSettings,
    required this.onRequestCallPhone,
    required this.onRefresh,
  });

  final ShieldState state;
  final Future<void> Function() onRequestCallScreening;
  final Future<void> Function() onOpenNotificationListener;
  final Future<void> Function() onOpenDndSettings;
  final Future<void> Function() onRequestBatteryExemption;
  final Future<void> Function() onRequestPostNotifications;
  final Future<void> Function() onOpenMobileNetworkSettings;
  final Future<void> Function() onRequestCallPhone;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final perms = state.permissions;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Autorisations Android',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Actualiser',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Active ces autorisations une seule fois pour que CallStoper puisse rejeter les appels classiques et WhatsApp en plein match.',
          style: const TextStyle(color: Colors.white70, height: 1.35),
        ),
        const SizedBox(height: 16),
        _PermissionCard(
          icon: Icons.phone_disabled,
          title: '1. Filtrage d\'appels (Obligatoire)',
          subtitle:
              'Permet de rejeter instantanément les appels téléphoniques classiques sans quitter eFootball.',
          granted: perms.callScreening,
          onTap: onRequestCallScreening,
        ),
        _PermissionCard(
          icon: Icons.notifications_active_outlined,
          title: '2. Accès aux notifications (Obligatoire)',
          subtitle:
              'Indispensable pour détecter et refuser automatiquement les appels WhatsApp et masquer les notifications.',
          granted: perms.notificationListener,
          onTap: onOpenNotificationListener,
        ),
        _PermissionCard(
          icon: Icons.do_not_disturb_on_outlined,
          title: '3. Ne Pas Déranger (Recommandé)',
          subtitle:
              'Coupe les bannières plein écran et les sonneries pendant ta session, puis rétablit ton réglage précédent.',
          granted: perms.dndAccess,
          onTap: onOpenDndSettings,
        ),
        _PermissionCard(
          icon: Icons.battery_charging_full,
          title: '4. Exemption batterie (Recommandé)',
          subtitle:
              'Empêche Android 12 de mettre CallStoper en veille pendant une longue session de jeu.',
          granted: perms.batteryOptimization,
          onTap: onRequestBatteryExemption,
        ),
        if (state.androidSdkInt >= 33)
          _PermissionCard(
            icon: Icons.notifications_outlined,
            title: '5. Notification de statut',
            subtitle:
                'Affiche une notification discrète indiquant que le bouclier est actif avec un bouton Désactiver.',
            granted: perms.postNotifications,
            onTap: onRequestPostNotifications,
          ),
        _PermissionCard(
          icon: Icons.phone_forwarded,
          title: 'Lancement direct codes 4G (Optionnel)',
          subtitle:
              'Permet de lancer **21* et ##21# en 1 clic sans passer par le clavier. Laisse désactivé si tu préfères choisir SIM 1 / SIM 2 à chaque fois.',
          granted: perms.callPhone,
          onTap: onRequestCallPhone,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131D2E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.signal_cellular_alt, color: Color(0xFF38BDF8)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Astuce anti-coupure 4G (VoLTE)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Si tu joues à eFootball en données mobiles (4G), vérifie que l\'option « Appels 4G / VoLTE » est activée sur ta carte SIM. Cela évite à ton réseau de basculer en 3G lorsqu\'un appel classique arrive avant son rejet.',
                style: TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onOpenMobileNetworkSettings,
                icon: const Icon(Icons.settings_cell),
                label: const Text('Ouvrir réglages réseau mobile'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131D2E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF10B981).withValues(alpha: 0.35),
            ),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.dashboard_customize_outlined,
                      color: Color(0xFF34D399)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Raccourci rapide (Quick Settings)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Text(
                'Glisse le panneau des réglages rapides d\'Android vers le bas, appuie sur le crayon (Modifier) et ajoute la tuile « CallStoper ». Tu pourras activer ou couper le bouclier en 1 geste sans même quitter eFootball !',
                style: TextStyle(color: Colors.white70, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final color = granted ? const Color(0xFF10B981) : const Color(0xFFF59E0B);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFF141C2B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (granted)
                    const Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 18,
                          color: Color(0xFF34D399),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Activée',
                          style: TextStyle(
                            color: Color(0xFF34D399),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    )
                  else
                    FilledButton.tonal(
                      onPressed: onTap,
                      child: const Text('Activer maintenant'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
