package com.cinemapp.service;

import com.cinemapp.entity.EmailToken;
import com.cinemapp.entity.User;
import com.cinemapp.repository.EmailTokenRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.security.PasswordHasher;
import com.cinemapp.security.TokenVersions;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

// Conferma dell'email dopo la registrazione e recupero della password con un link via email.
// Le richieste per email inesistenti non danno errore: non si scopre chi è registrato
@Slf4j
@Service
public class AccountEmailService {

    static final Duration VERIFY_VALIDITY = Duration.ofHours(24);
    static final Duration RESET_VALIDITY = Duration.ofHours(1);
    // Al massimo tante email dello stesso tipo all'ora per account
    static final int MAX_PER_HOUR = 3;

    public enum VerifyResult { OK, INVALID }

    private final EmailTokenRepository tokenRepository;
    private final UserRepository userRepository;
    private final PasswordHasher passwordHasher;
    private final TokenVersions tokenVersions;
    private final MailService mailService;
    private final String publicUrl;
    private final SecureRandom random = new SecureRandom();

    public AccountEmailService(EmailTokenRepository tokenRepository,
                               UserRepository userRepository,
                               PasswordHasher passwordHasher,
                               TokenVersions tokenVersions,
                               MailService mailService,
                               @Value("${cinemapp.public-url:https://twoseatsapp.com}") String publicUrl) {
        this.tokenRepository = tokenRepository;
        this.userRepository = userRepository;
        this.passwordHasher = passwordHasher;
        this.tokenVersions = tokenVersions;
        this.mailService = mailService;
        this.publicUrl = publicUrl.replaceAll("/+$", "");
    }

    // ---------- Conferma dell'email ----------

    // Dopo la registrazione. Se l'email non parte l'account resta: si può chiedere di nuovo dall'app
    @Transactional
    public void sendVerification(UUID userId) {
        User user = userRepository.findById(userId).orElseThrow();
        try {
            sendVerificationTo(user);
        } catch (ResponseStatusException e) {
            log.warn("Email di conferma per {} non inviata alla registrazione", user.getUsername());
        }
    }

    // "Non mi è arrivata l'email": solo per account esistenti e non ancora confermati
    @Transactional
    public void resendVerification(String email) {
        userRepository.findByEmailIgnoreCase(clean(email))
                .filter(u -> Boolean.FALSE.equals(u.getEmailVerified()))
                .filter(u -> underLimit(u, EmailToken.Purpose.VERIFY))
                .ifPresent(this::sendVerificationTo);
    }

    // Il link dell'email apre questo: conferma l'account (anche se era già confermato, va bene)
    @Transactional
    public VerifyResult verify(String token) {
        EmailToken t = valid(token, EmailToken.Purpose.VERIFY);
        if (t == null) {
            // Link aperto di nuovo (capita spesso): se l'account è già confermato va bene così
            boolean alreadyDone = token != null && tokenRepository.findByTokenHash(hash(token.trim()))
                    .filter(old -> old.getPurpose() == EmailToken.Purpose.VERIFY)
                    .map(old -> Boolean.TRUE.equals(old.getUser().getEmailVerified()))
                    .orElse(false);
            return alreadyDone ? VerifyResult.OK : VerifyResult.INVALID;
        }
        User user = t.getUser();
        user.setEmailVerified(true);
        userRepository.save(user);
        tokenRepository.useAll(user.getId(), EmailToken.Purpose.VERIFY, LocalDateTime.now());
        return VerifyResult.OK;
    }

    private void sendVerificationTo(User user) {
        String link = publicUrl + "/api/auth/verify-email?token=" + newToken(user, EmailToken.Purpose.VERIFY, VERIFY_VALIDITY);
        mailService.send(user.getEmail(), verificationMessage(user.getUsername(), link));
    }

    // ---------- Recupero della password ----------

    @Transactional
    public void requestReset(String email) {
        userRepository.findByEmailIgnoreCase(clean(email))
                .filter(u -> underLimit(u, EmailToken.Purpose.RESET))
                .ifPresent(user -> {
                    String link = publicUrl + "/?reset=" + newToken(user, EmailToken.Purpose.RESET, RESET_VALIDITY);
                    mailService.send(user.getEmail(), resetMessage(user.getUsername(), link));
                });
    }

    // Nuova password dal link: escono tutti i dispositivi, e l'email risulta confermata
    @Transactional
    public void resetPassword(String token, String password) {
        if (password == null || password.length() < 8) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "La password deve avere almeno 8 caratteri");
        }
        EmailToken t = valid(token, EmailToken.Purpose.RESET);
        if (t == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Il link è scaduto o è già stato usato. Chiedine uno nuovo da \"Password dimenticata?\"");
        }
        User user = t.getUser();
        user.setPassword(passwordHasher.hash(password));
        user.setEmailVerified(true);
        userRepository.save(user);
        tokenRepository.useAll(user.getId(), EmailToken.Purpose.RESET, LocalDateTime.now());
        tokenVersions.bump(user.getId());
    }

    // ---------- Testi delle email ----------

    static MailMessage verificationMessage(String username, String link) {
        return new MailMessage(
                "Benvenuto su TwoSeats 🍿 Conferma la tua email",
                "Un clic e il tuo posto in sala è pronto.",
                "Il tuo posto è quasi pronto, " + username + "!",
                "Grazie per esserti registrato su TwoSeats. Conferma il tuo indirizzo email e potrai entrare: "
                        + "ci vuole un secondo.",
                "Conferma la mia email",
                link,
                List.of(
                        new MailMessage.Highlight("📖", "Il tuo diario",
                                "Tieni traccia di film e serie che guardi, con voti e recensioni."),
                        new MailMessage.Highlight("🍿", "Cosa guardo stasera?",
                                "Consigli in base al tuo umore e alle piattaforme a cui sei abbonato."),
                        new MailMessage.Highlight("🎬", "Il Match",
                                "Scegliete insieme cosa guardare: votate i titoli e vince quello che piace a tutti.")),
                "Il link vale 24 ore. Se non ti sei registrato tu, ignora questa email: senza conferma l'account "
                        + "non si attiva.");
    }

    static MailMessage resetMessage(String username, String link) {
        return new MailMessage(
                "Reimposta la password di TwoSeats",
                "Il link vale un'ora: scegli la tua nuova password.",
                "Nuova password in arrivo",
                "Ciao " + username + ", abbiamo ricevuto una richiesta per cambiare la password del tuo account "
                        + "TwoSeats. Premi il pulsante e scegline una nuova.",
                "Scegli una nuova password",
                link,
                List.of(new MailMessage.Highlight("🔒", "Per la tua sicurezza",
                        "Dopo il cambio usciamo da tutti i dispositivi in cui avevi fatto l'accesso.")),
                "Il link vale un'ora e si può usare una volta sola. Se non hai chiesto tu il cambio, ignora "
                        + "questa email: la tua password resta quella di sempre.");
    }

    // ---------- Codici ----------

    // Il codice va solo nel link; nel database resta l'impronta
    private String newToken(User user, EmailToken.Purpose purpose, Duration validity) {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        tokenRepository.save(EmailToken.builder()
                .user(user)
                .purpose(purpose)
                .tokenHash(hash(token))
                .expiresAt(LocalDateTime.now().plus(validity))
                .build());
        return token;
    }

    private EmailToken valid(String token, EmailToken.Purpose purpose) {
        if (token == null || token.isBlank()) return null;
        return tokenRepository.findByTokenHash(hash(token.trim()))
                .filter(t -> t.getPurpose() == purpose)
                .filter(t -> t.getUsedAt() == null)
                .filter(t -> t.getExpiresAt().isAfter(LocalDateTime.now()))
                .orElse(null);
    }

    private boolean underLimit(User user, EmailToken.Purpose purpose) {
        long recent = tokenRepository.countByUserIdAndPurposeAndCreatedAtAfter(
                user.getId(), purpose, LocalDateTime.now().minusHours(1));
        if (recent >= MAX_PER_HOUR) {
            log.warn("Troppe email {} per {}: richiesta ignorata", purpose, user.getUsername());
            return false;
        }
        return true;
    }

    static String hash(String token) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static String clean(String email) {
        return email == null ? "" : email.trim();
    }
}
