import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../providers/auth_provider.dart';
import '../services/moderation_service.dart';
import '../services/notification_service.dart';
import '../services/user_service.dart';
import '../services/watchlist_service.dart';
import '../theme/app_theme.dart';
import '../utils/password_rules.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/password_field.dart';
import '../widgets/ui/genre_preferences_sheet.dart';
import '../widgets/ui/subscription_picker.dart';
import 'about_screen.dart';
import 'blocked_users_screen.dart';
import 'login_screen.dart';
import 'reports_screen.dart';

// Impostazioni: preferenze, privacy, informazioni, uscita e cancellazione dell'account
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final UserService _userService = UserService();
  bool _exporting = false;

  // Solo per i moderatori: la voce "Segnalazioni" con il numero da controllare
  bool _moderator = false;
  int _openReports = 0;

  @override
  void initState() {
    super.initState();
    _loadModeration();
  }

  Future<void> _loadModeration() async {
    try {
      final status = await ModerationService().status();
      if (!mounted) return;
      setState(() {
        _moderator = status.moderator;
        _openReports = status.open;
      });
    } catch (_) {
      // Senza risposta la voce resta nascosta
    }
  }

  Future<void> _openReportsScreen() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen()));
    _loadModeration();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openSubscriptions() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SubscriptionsSheet(),
    );
    if (saved == true && mounted) {
      // Gli abbonamenti cambiano le righe della Home
      WatchlistService.changes.value++;
      _snack("Abbonamenti salvati.");
    }
  }

  Future<void> _openPreferences() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const GenrePreferencesSheet(),
    );
    if (saved == true && mounted) {
      WatchlistService.changes.value++;
      _snack("Generi salvati: i consigli si aggiornano.");
    }
  }

  // Tutti i propri dati in un file JSON: sul web si scarica, nell'app si condivide o si salva
  Future<void> _exportData() async {
    setState(() => _exporting = true);
    try {
      final data = await _userService.exportData();
      final bytes = utf8.encode(const JsonEncoder.withIndent("  ").convert(data));
      final file = XFile.fromData(bytes, mimeType: "application/json", name: "twoseats-i-miei-dati.json");
      if (kIsWeb) {
        await file.saveTo("twoseats-i-miei-dati.json");
        if (mounted) _snack("File salvato nei download.");
      } else {
        await Share.shareXFiles([file]);
      }
    } catch (e) {
      if (mounted) _snack(friendlyError(e));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _openPrivacy() {
    launchUrl(Uri.parse("${ApiConfig.webAppUrl}/privacy.html"), mode: LaunchMode.externalApplication);
  }

  Future<void> _leave({String? message}) async {
    NotificationService.stop();
    UserService.subscriptions.value = null;
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Vuoi uscire?"),
        content: const Text("Dovrai accedere di nuovo con email e password."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Annulla")),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Esci", style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _leave();
  }

  Future<void> _changePassword() async {
    final token = await showDialog<String>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (token == null || !mounted) return;
    final auth = context.read<AuthProvider>();
    await auth.replaceToken(token);
    // Le notifiche in tempo reale si ricollegano con il token nuovo
    final userId = auth.user?["id"]?.toString();
    if (userId != null) NotificationService.start(userId);
    _snack("Password cambiata. Gli altri dispositivi dovranno accedere di nuovo.");
  }

  Future<void> _logoutEverywhere() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Uscire da tutti i dispositivi?"),
        content: const Text(
          "Esci da questo telefono e da qualsiasi altro dispositivo o browser in cui hai fatto l'accesso. "
          "Utile se hai perso il telefono o hai usato un computer non tuo.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Annulla")),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Esci ovunque", style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _userService.logoutEverywhere();
      if (mounted) await _leave(message: "Sei uscito da tutti i dispositivi.");
    } catch (e) {
      if (mounted) _snack(friendlyError(e));
    }
  }

  Future<void> _deleteAccount() async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(onExport: _exportData),
    );
    if (deleted == true && mounted) {
      await _leave(message: "Account cancellato. Ci dispiace vederti andare via.");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Impostazioni")),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _buildAccount(),
          _section("Preferenze"),
          _tile(Icons.subscriptions_outlined, "I tuoi abbonamenti", _openSubscriptions),
          _tile(Icons.tune_rounded, "Generi preferiti", _openPreferences),
          _section("Sicurezza"),
          _tile(Icons.password_rounded, "Cambia password", _changePassword),
          _tile(Icons.devices_other_rounded, "Esci da tutti i dispositivi", _logoutEverywhere),
          _section("Privacy"),
          _tile(Icons.block_rounded, "Utenti bloccati", () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockedUsersScreen()));
          }),
          ListTile(
            leading: const Icon(Icons.download_rounded),
            title: const Text("Scarica i tuoi dati"),
            subtitle: const Text(
              "Diario, recensioni, commenti, liste e preferenze in un file",
              style: TextStyle(color: AppColors.textFaint),
            ),
            trailing: _exporting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
            onTap: _exporting ? null : _exportData,
          ),
          _tile(Icons.visibility_outlined, "Cosa vedono gli altri", _showVisibility),
          _tile(Icons.privacy_tip_outlined, "Informativa sulla privacy", _openPrivacy),
          if (_moderator) ...[
            _section("Moderazione"),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text("Segnalazioni"),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_openReports > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        "$_openReports",
                        style: const TextStyle(color: AppColors.onAccent, fontWeight: FontWeight.w800),
                      ),
                    ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
                ],
              ),
              onTap: _openReportsScreen,
            ),
          ],
          _section("TwoSeats"),
          _tile(Icons.info_outline_rounded, "Informazioni e fonti dei dati", () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()));
          }),
          const Divider(height: 32),
          _tile(Icons.logout_rounded, "Esci", _logout),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: AppColors.error),
            title: const Text("Elimina account", style: TextStyle(color: AppColors.error)),
            subtitle: const Text(
              "Cancella per sempre l'account e tutto quello che contiene",
              style: TextStyle(color: AppColors.textFaint),
            ),
            onTap: _deleteAccount,
          ),
        ],
      ),
    );
  }

  // Chi sei: username ed email dell'account
  Widget _buildAccount() {
    final user = context.watch<AuthProvider>().user;
    final username = user?["username"]?.toString() ?? "";
    final email = user?["email"]?.toString() ?? "";
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: [
          ValueListenableBuilder<int?>(
            valueListenable: UserService.myAvatarVersion,
            builder: (context, version, _) => UserAvatar(
              username: username,
              size: 52,
              highlighted: true,
              userId: user?["id"]?.toString(),
              avatarVersion: version,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(username, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(20)),
                const SizedBox(height: 2),
                Text(email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showVisibility() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Cosa vedono gli altri"),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _VisibilityRow(icon: Icons.public_rounded, text: "Username, foto profilo, diario con voti e recensioni, lista Da vedere, statistiche e follower."),
            SizedBox(height: 12),
            _VisibilityRow(icon: Icons.lock_outline_rounded, text: "Email, abbonamenti e preferenze restano privati."),
            SizedBox(height: 12),
            _VisibilityRow(icon: Icons.block_rounded, text: "Chi blocchi non vede niente di tuo, e tu niente di suo."),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Ho capito")),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 6),
        child: Text(title, style: AppText.display(15).copyWith(color: AppColors.textMuted)),
      );

  Widget _tile(IconData icon, String title, VoidCallback onTap) => ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
        onTap: onTap,
      );
}

// Conferma della cancellazione: spiega cosa si perde e chiede la password
class _DeleteAccountDialog extends StatefulWidget {
  final VoidCallback onExport;

  const _DeleteAccountDialog({required this.onExport});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _password = TextEditingController();
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await UserService().deleteAccount(_password.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Eliminare l'account?"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Cancelliamo per sempre diario, recensioni, commenti, Mi piace, liste, follower e stanze del Match. "
            "Non si può annullare.",
            style: TextStyle(height: 1.45),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: widget.onExport,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text("Prima scarica una copia dei tuoi dati"),
            ),
          ),
          const SizedBox(height: 16),
          PasswordField(
            controller: _password,
            label: "Password per confermare",
            errorText: _error,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.pop(context, false),
          child: const Text("Annulla"),
        ),
        // Rosso solo quando si può davvero premere: disattivato resta grigio
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          onPressed: _deleting || _password.text.isEmpty ? null : _delete,
          child: _deleting
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text("Elimina per sempre"),
        ),
      ],
    );
  }
}

// Cambio password: chiude restituendo il nuovo token, oppure null se annullato
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _valid => _current.text.isNotEmpty && passwordProblem(_next.text, _confirm.text) == null;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final token = await UserService().changePassword(_current.text, _next.text);
      if (mounted) Navigator.pop(context, token);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Cambia password"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PasswordField(
            controller: _current,
            label: "Password attuale",
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          PasswordField(
            controller: _next,
            label: "Nuova password",
            helperText: "Almeno 8 caratteri",
            errorText: _error,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          PasswordField(
            controller: _confirm,
            label: "Ripeti la nuova password",
            errorText: confirmFieldError(_next.text, _confirm.text),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text("Annulla"),
        ),
        TextButton(
          onPressed: _saving || !_valid ? null : _save,
          child: _saving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text("Salva"),
        ),
      ],
    );
  }
}

class _VisibilityRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _VisibilityRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.accent),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
      ],
    );
  }
}
