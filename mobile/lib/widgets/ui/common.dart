import 'package:flutter/material.dart';
import '../../config/api_config.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';

// Avatar: la foto profilo se c'è (userId + avatarVersion), altrimenti l'iniziale dello username.
// avatarVersion entra nell'indirizzo: una foto nuova non viene confusa con quella vecchia in cache
class UserAvatar extends StatelessWidget {
  final String username;
  final double size;
  final bool highlighted;
  final String? userId;
  final int? avatarVersion;

  const UserAvatar({
    super.key,
    required this.username,
    this.size = 36,
    this.highlighted = false,
    this.userId,
    this.avatarVersion,
  });

  static String imageUrl(String userId, int version) => "${ApiConfig.webAppUrl}/avatars/$userId?v=$version";

  @override
  Widget build(BuildContext context) {
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: highlighted ? AppColors.accent : AppColors.surfaceHighest,
      ),
      child: Text(
        username.isNotEmpty ? username[0].toUpperCase() : "?",
        style: AppText.display(size * 0.44).copyWith(
          color: highlighted ? AppColors.onAccent : AppColors.textPrimary,
        ),
      ),
    );
    if (userId == null || avatarVersion == null) return initial;

    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Anello ambra per sé stessi, come l'iniziale evidenziata
        border: highlighted ? Border.all(color: AppColors.accent, width: 2) : null,
      ),
      child: ClipOval(
        child: Image.network(
          imageUrl(userId!, avatarVersion!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * dpr).round(),
          semanticLabel: "Foto profilo di $username",
          // Mentre arriva e se non arriva: l'iniziale
          frameBuilder: (context, child, frame, sync) => frame == null && !sync ? initial : child,
          errorBuilder: (_, __, ___) => initial,
        ),
      ),
    );
  }
}

// Stato vuoto o di errore: spiega cosa succede e, se serve, cosa fare
class MessageState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  const MessageState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 40,
            color: isError ? AppColors.error : AppColors.textFaint,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.display(20),
          ),
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, height: 1.45),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

// Messaggio d'errore leggibile al posto del testo grezzo dell'eccezione.
// Gli errori del backend hanno già un messaggio in italiano: si usa quello
String friendlyError(Object error) {
  if (error is ApiException) return error.message;
  final text = error.toString();
  if (text.contains("401") || text.contains("403")) {
    return "Email o password non corretti.";
  }
  if (text.contains("409")) {
    return "Username o email già in uso.";
  }
  if (text.contains("SocketException") ||
      text.contains("ClientException") ||
      text.contains("Failed host lookup") ||
      text.contains("XMLHttpRequest")) {
    return "Impossibile raggiungere il server. Controlla la connessione e riprova.";
  }
  return "Qualcosa è andato storto. Riprova tra poco.";
}

// Pulsante pieno che mostra un piccolo indicatore mentre lavora,
// senza cambiare dimensione
class LoadingFilledButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;
  final IconData? icon;

  const LoadingFilledButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fast),
        child: isLoading
            ? const SizedBox(
                key: ValueKey("loading"),
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.textMuted,
                ),
              )
            : Row(
                key: const ValueKey("label"),
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(label),
                ],
              ),
      ),
    );
  }
}
